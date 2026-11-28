package com.medicabinet.invoice;

import com.medicabinet.audit.AuditAction;
import com.medicabinet.audit.AuditService;
import com.medicabinet.common.DocumentNumberService;
import com.medicabinet.common.DocumentNumberService.DocumentType;
import com.medicabinet.common.PageResponse;
import com.medicabinet.consultation.Consultation;
import com.medicabinet.consultation.ConsultationRepository;
import com.medicabinet.doctor.Doctor;
import com.medicabinet.doctor.DoctorRepository;
import com.medicabinet.exception.ApiException;
import com.medicabinet.invoice.dto.InvoiceDtos.InvoiceCreateRequest;
import com.medicabinet.invoice.dto.InvoiceDtos.InvoiceResponse;
import com.medicabinet.invoice.dto.InvoiceDtos.InvoiceUpdateRequest;
import com.medicabinet.invoice.dto.InvoiceDtos.PaymentRequest;
import com.medicabinet.invoice.dto.InvoiceDtos.PaymentResponse;
import com.medicabinet.notification.NotificationService;
import com.medicabinet.notification.NotificationType;
import com.medicabinet.patient.Patient;
import com.medicabinet.patient.PatientRepository;
import com.medicabinet.payment.Payment;
import com.medicabinet.payment.PaymentRepository;
import com.medicabinet.security.AccessGuard;
import com.medicabinet.security.AuthenticatedUser;
import com.medicabinet.security.CurrentUser;
import com.medicabinet.settings.SettingsService;
import com.medicabinet.user.Role;
import com.medicabinet.user.UserRepository;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Clock;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.Collection;
import java.util.EnumSet;
import java.util.List;
import java.util.Map;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Factures et paiements (MAD). Le reste à payer et le statut sont toujours calculés,
 * jamais saisis. L'encaissement verrouille la facture pour éviter un double paiement concurrent.
 */
@Service
@RequiredArgsConstructor
public class InvoiceService {

    public static final EnumSet<InvoiceStatus> OPEN = EnumSet.of(InvoiceStatus.UNPAID, InvoiceStatus.PARTIALLY_PAID);

    private final InvoiceRepository invoiceRepository;
    private final PaymentRepository paymentRepository;
    private final ConsultationRepository consultationRepository;
    private final PatientRepository patientRepository;
    private final DoctorRepository doctorRepository;
    private final UserRepository userRepository;
    private final DocumentNumberService documentNumberService;
    private final SettingsService settingsService;
    private final NotificationService notificationService;
    private final AccessGuard accessGuard;
    private final AuditService auditService;
    private final Clock clock;

    @Transactional(readOnly = true)
    public PageResponse<InvoiceResponse> search(Long patientId, InvoiceStatus status, boolean unpaidOnly,
                                                LocalDate from, LocalDate to, Pageable pageable) {
        AuthenticatedUser user = CurrentUser.get();
        Long effectivePatient = patientId;
        Long effectiveDoctor = null;
        if (user.is(Role.PATIENT)) {
            effectivePatient = accessGuard.currentPatient().getId();
        } else if (user.is(Role.DOCTOR)) {
            effectiveDoctor = accessGuard.currentDoctor().getId();
        }
        Collection<InvoiceStatus> statuses = status != null ? EnumSet.of(status)
                : unpaidOnly ? OPEN : EnumSet.allOf(InvoiceStatus.class);
        return PageResponse.of(invoiceRepository.search(effectivePatient, effectiveDoctor, statuses, from, to, pageable),
                i -> InvoiceResponse.from(i, null));
    }

    @Transactional(readOnly = true)
    public InvoiceResponse get(Long id) {
        Invoice invoice = findAccessible(id);
        return InvoiceResponse.from(invoice, payments(id));
    }

    @Transactional
    public InvoiceResponse create(InvoiceCreateRequest request) {
        Patient patient;
        Doctor doctor = null;
        Consultation consultation = null;
        if (request.consultationId() != null) {
            consultation = consultationRepository.findWithDetailsById(request.consultationId())
                    .orElseThrow(() -> ApiException.notFound("Consultation"));
            if (invoiceRepository.existsByConsultationId(consultation.getId())) {
                throw ApiException.conflict("INVOICE_ALREADY_EXISTS", "Cette consultation est déjà facturée.");
            }
            patient = consultation.getPatient();
            doctor = consultation.getDoctor();
        } else {
            if (request.patientId() == null) {
                throw ApiException.badRequest("PATIENT_REQUIRED", "Indiquez la consultation ou le patient à facturer.");
            }
            patient = patientRepository.findById(request.patientId()).orElseThrow(() -> ApiException.notFound("Patient"));
            if (request.doctorId() != null) {
                doctor = doctorRepository.findWithUserById(request.doctorId())
                        .orElseThrow(() -> ApiException.notFound("Médecin"));
            }
        }
        BigDecimal total = request.totalAmount() != null ? request.totalAmount()
                : doctor != null ? doctor.getConsultationFee()
                : settingsService.current().getDefaultConsultationFee();
        if (total == null || total.signum() <= 0) {
            throw ApiException.businessRule("INVALID_AMOUNT", "Le montant total doit être strictement positif.");
        }

        Invoice invoice = new Invoice();
        invoice.setNumber(documentNumberService.next(DocumentType.INVOICE));
        invoice.setPatient(patient);
        invoice.setDoctor(doctor);
        invoice.setConsultation(consultation);
        invoice.setInvoiceDate(LocalDate.now(clock));
        invoice.setDescription(request.description() == null || request.description().isBlank()
                ? (consultation != null ? "Consultation - " + consultation.getReason() : "Acte médical")
                : request.description().trim());
        invoice.changeTotal(total.setScale(2, RoundingMode.HALF_UP));
        invoice.setCreatedBy(userRepository.getReferenceById(CurrentUser.get().id()));
        invoiceRepository.save(invoice);

        auditService.log(AuditAction.CREATE, "INVOICE", invoice.getId(),
                Map.of("numero", invoice.getNumber(), "montant", invoice.getTotalAmount()));
        if (patient.getUser() != null) {
            notificationService.notify(patient.getUser(), NotificationType.INVOICE_AVAILABLE, "Facture disponible",
                    "Votre facture %s d'un montant de %s DH est disponible.".formatted(
                            invoice.getNumber(), invoice.getTotalAmount()),
                    "INVOICE", invoice.getId());
        }
        return InvoiceResponse.from(invoice, List.of());
    }

    @Transactional
    public InvoiceResponse update(Long id, InvoiceUpdateRequest request) {
        Invoice invoice = invoiceRepository.findByIdForUpdate(id).orElseThrow(() -> ApiException.notFound("Facture"));
        invoice.changeTotal(request.totalAmount());
        if (request.description() != null && !request.description().isBlank()) {
            invoice.setDescription(request.description().trim());
        }
        auditService.log(AuditAction.UPDATE, "INVOICE", id, Map.of("montant", invoice.getTotalAmount()));
        return InvoiceResponse.from(findAccessible(id), payments(id));
    }

    /**
     * Encaissement. Verrou pessimiste sur la facture : deux paiements simultanés sont traités
     * l'un après l'autre et ne peuvent pas dépasser le total.
     */
    @Transactional
    public InvoiceResponse addPayment(Long invoiceId, PaymentRequest request) {
        Invoice invoice = invoiceRepository.findByIdForUpdate(invoiceId)
                .orElseThrow(() -> ApiException.notFound("Facture"));
        BigDecimal amount = request.amount().setScale(2, RoundingMode.HALF_UP);
        invoice.applyPayment(amount);

        Payment payment = new Payment();
        payment.setInvoice(invoice);
        payment.setAmount(amount);
        payment.setMethod(request.method());
        payment.setReference(request.reference() == null || request.reference().isBlank()
                ? null : request.reference().trim());
        payment.setPaidAt(LocalDateTime.now(clock));
        payment.setReceivedBy(userRepository.getReferenceById(CurrentUser.get().id()));
        paymentRepository.save(payment);

        auditService.log(AuditAction.PAYMENT, "INVOICE", invoiceId,
                Map.of("montant", amount, "moyen", request.method(), "statut", invoice.getStatus()));
        return InvoiceResponse.from(findAccessible(invoiceId), payments(invoiceId));
    }

    @Transactional(readOnly = true)
    public List<PaymentResponse> listPayments(Long invoiceId) {
        findAccessible(invoiceId);
        return payments(invoiceId);
    }

    // ------------------------------------------------------------------ outils

    private List<PaymentResponse> payments(Long invoiceId) {
        return paymentRepository.findByInvoiceIdOrderByPaidAtAsc(invoiceId).stream().map(PaymentResponse::from).toList();
    }

    /** ADMIN / SECRETARY : toutes. DOCTOR : les siennes. PATIENT : les siennes (404 sinon). */
    private Invoice findAccessible(Long id) {
        Invoice invoice = invoiceRepository.findWithDetailsById(id).orElseThrow(() -> ApiException.notFound("Facture"));
        AuthenticatedUser user = CurrentUser.get();
        boolean allowed = switch (user.role()) {
            case ADMIN, SECRETARY -> true;
            case DOCTOR -> invoice.getDoctor() != null
                    && invoice.getDoctor().getId().equals(accessGuard.currentDoctor().getId());
            case PATIENT -> invoice.getPatient().getId().equals(accessGuard.currentPatient().getId());
        };
        if (!allowed) {
            throw ApiException.notFound("Facture");
        }
        return invoice;
    }
}
