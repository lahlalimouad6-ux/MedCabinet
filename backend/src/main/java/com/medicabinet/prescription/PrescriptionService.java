package com.medicabinet.prescription;

import com.medicabinet.audit.AuditAction;
import com.medicabinet.audit.AuditService;
import com.medicabinet.common.DocumentNumberService;
import com.medicabinet.common.DocumentNumberService.DocumentType;
import com.medicabinet.common.PageResponse;
import com.medicabinet.consultation.Consultation;
import com.medicabinet.consultation.ConsultationService;
import com.medicabinet.doctor.Doctor;
import com.medicabinet.exception.ApiException;
import com.medicabinet.notification.NotificationService;
import com.medicabinet.notification.NotificationType;
import com.medicabinet.prescription.dto.PrescriptionDtos.ItemRequest;
import com.medicabinet.prescription.dto.PrescriptionDtos.PrescriptionCreateRequest;
import com.medicabinet.prescription.dto.PrescriptionDtos.PrescriptionResponse;
import com.medicabinet.prescription.dto.PrescriptionDtos.PrescriptionSummary;
import com.medicabinet.prescription.dto.PrescriptionDtos.PrescriptionUpdateRequest;
import com.medicabinet.security.AccessGuard;
import com.medicabinet.security.AuthenticatedUser;
import com.medicabinet.security.CurrentUser;
import com.medicabinet.user.Role;
import java.time.Clock;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.EnumSet;
import java.util.List;
import java.util.Map;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Ordonnances. Cycle : DRAFT (modifiable) -> ISSUED (figée, visible par le patient) -> CANCELLED.
 * Le patient ne voit jamais les brouillons.
 */
@Service
@RequiredArgsConstructor
public class PrescriptionService {

    private static final EnumSet<PrescriptionStatus> VISIBLE_TO_PATIENT =
            EnumSet.of(PrescriptionStatus.ISSUED, PrescriptionStatus.CANCELLED);

    private final PrescriptionRepository repository;
    private final ConsultationService consultationService;
    private final DocumentNumberService documentNumberService;
    private final NotificationService notificationService;
    private final AccessGuard accessGuard;
    private final AuditService auditService;
    private final Clock clock;

    @Transactional(readOnly = true)
    public PageResponse<PrescriptionSummary> search(Long patientId, Long consultationId, Pageable pageable) {
        AuthenticatedUser user = CurrentUser.get();
        if (user.is(Role.PATIENT)) {
            return PageResponse.of(repository.search(accessGuard.currentPatient().getId(), null, consultationId,
                    VISIBLE_TO_PATIENT, pageable), PrescriptionSummary::from);
        }
        if (!user.is(Role.DOCTOR)) {
            throw ApiException.forbidden("Les ordonnances sont réservées au médecin traitant et au patient.");
        }
        Doctor doctor = accessGuard.currentDoctor();
        if (patientId != null) {
            if (!accessGuard.doctorFollowsPatient(doctor.getId(), patientId)) {
                throw ApiException.notFound("Patient");
            }
            return PageResponse.of(repository.search(patientId, null, consultationId,
                    EnumSet.allOf(PrescriptionStatus.class), pageable), PrescriptionSummary::from);
        }
        return PageResponse.of(repository.search(null, doctor.getId(), consultationId,
                EnumSet.allOf(PrescriptionStatus.class), pageable), PrescriptionSummary::from);
    }

    @Transactional(readOnly = true)
    public PrescriptionResponse get(Long id) {
        Prescription prescription = find(id);
        accessGuard.assertCanViewMedicalData(prescription.getPatient());
        if (CurrentUser.get().is(Role.PATIENT) && !VISIBLE_TO_PATIENT.contains(prescription.getStatus())) {
            throw ApiException.notFound("Ordonnance");
        }
        return PrescriptionResponse.from(prescription);
    }

    @Transactional
    public PrescriptionResponse create(PrescriptionCreateRequest request) {
        Consultation consultation = consultationService.findOwned(request.consultationId());
        Prescription prescription = new Prescription();
        prescription.setNumber(documentNumberService.next(DocumentType.PRESCRIPTION));
        prescription.setConsultation(consultation);
        prescription.setPatient(consultation.getPatient());
        prescription.setDoctor(consultation.getDoctor());
        prescription.setPrescriptionDate(LocalDate.now(clock));
        prescription.setRecommendations(request.recommendations());
        prescription.replaceItems(toItems(request.items()));
        repository.save(prescription);
        auditService.log(AuditAction.CREATE, "PRESCRIPTION", prescription.getId(),
                Map.of("numero", prescription.getNumber(), "lignes", request.items().size()));
        return PrescriptionResponse.from(prescription);
    }

    @Transactional
    public PrescriptionResponse update(Long id, PrescriptionUpdateRequest request) {
        Prescription prescription = findOwned(id);
        if (prescription.getStatus() != PrescriptionStatus.DRAFT) {
            throw ApiException.businessRule("PRESCRIPTION_NOT_EDITABLE",
                    "Une ordonnance émise ne peut plus être modifiée : annulez-la et rédigez-en une nouvelle.");
        }
        prescription.setRecommendations(request.recommendations());
        prescription.replaceItems(toItems(request.items()));
        auditService.log(AuditAction.UPDATE, "PRESCRIPTION", id, Map.of("lignes", request.items().size()));
        return PrescriptionResponse.from(prescription);
    }

    /** Émission : l'ordonnance devient visible et téléchargeable par le patient, qui est notifié. */
    @Transactional
    public PrescriptionResponse issue(Long id) {
        Prescription prescription = findOwned(id);
        if (prescription.getStatus() != PrescriptionStatus.DRAFT) {
            throw ApiException.businessRule("PRESCRIPTION_NOT_DRAFT", "Seul un brouillon peut être émis.");
        }
        if (prescription.getItems().isEmpty()) {
            throw ApiException.businessRule("PRESCRIPTION_EMPTY", "L'ordonnance ne contient aucun médicament.");
        }
        prescription.setStatus(PrescriptionStatus.ISSUED);
        prescription.setIssuedAt(LocalDateTime.now(clock));
        auditService.log(AuditAction.STATUS_CHANGE, "PRESCRIPTION", id, Map.of("to", PrescriptionStatus.ISSUED));
        if (prescription.getPatient().getUser() != null) {
            notificationService.notify(prescription.getPatient().getUser(), NotificationType.PRESCRIPTION_ISSUED,
                    "Nouvelle ordonnance",
                    "Votre ordonnance %s rédigée par %s est disponible.".formatted(
                            prescription.getNumber(), prescription.getDoctor().getFullName()),
                    "PRESCRIPTION", id);
        }
        return PrescriptionResponse.from(prescription);
    }

    @Transactional
    public PrescriptionResponse cancel(Long id) {
        Prescription prescription = findOwned(id);
        if (prescription.getStatus() == PrescriptionStatus.CANCELLED) {
            throw ApiException.businessRule("PRESCRIPTION_ALREADY_CANCELLED", "Cette ordonnance est déjà annulée.");
        }
        prescription.setStatus(PrescriptionStatus.CANCELLED);
        auditService.log(AuditAction.STATUS_CHANGE, "PRESCRIPTION", id, Map.of("to", PrescriptionStatus.CANCELLED));
        return PrescriptionResponse.from(prescription);
    }

    // ------------------------------------------------------------------ outils

    private Prescription find(Long id) {
        return repository.findWithDetailsById(id).orElseThrow(() -> ApiException.notFound("Ordonnance"));
    }

    private Prescription findOwned(Long id) {
        Doctor doctor = accessGuard.currentDoctor();
        Prescription prescription = find(id);
        if (!prescription.getDoctor().getId().equals(doctor.getId())) {
            throw ApiException.notFound("Ordonnance");
        }
        return prescription;
    }

    private static List<PrescriptionItem> toItems(List<ItemRequest> requests) {
        return requests.stream().map(r -> {
            PrescriptionItem item = new PrescriptionItem();
            item.setMedicationName(r.medicationName().trim());
            item.setDosage(r.dosage().trim());
            item.setFrequency(r.frequency().trim());
            item.setDuration(r.duration().trim());
            item.setInstructions(r.instructions() == null || r.instructions().isBlank() ? null : r.instructions().trim());
            return item;
        }).toList();
    }
}
