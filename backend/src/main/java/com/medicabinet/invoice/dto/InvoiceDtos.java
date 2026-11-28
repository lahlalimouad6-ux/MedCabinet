package com.medicabinet.invoice.dto;

import com.medicabinet.invoice.Invoice;
import com.medicabinet.invoice.InvoiceStatus;
import com.medicabinet.payment.Payment;
import com.medicabinet.payment.PaymentMethod;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;

public final class InvoiceDtos {

    private InvoiceDtos() {
    }

    /**
     * @param consultationId consultation facturée (patient et médecin en sont déduits)
     * @param patientId      obligatoire uniquement sans consultation
     * @param totalAmount    facultatif avec consultation : tarif du médecin par défaut
     */
    public record InvoiceCreateRequest(
            Long consultationId,
            Long patientId,
            Long doctorId,
            @DecimalMin(value = "0.01", message = "Le montant doit être strictement positif.")
            @Digits(integer = 8, fraction = 2, message = "Montant invalide (2 décimales maximum).")
            BigDecimal totalAmount,
            @Size(max = 255) String description) {
    }

    public record InvoiceUpdateRequest(
            @NotNull(message = "Le montant est obligatoire.")
            @DecimalMin(value = "0.01", message = "Le montant doit être strictement positif.")
            @Digits(integer = 8, fraction = 2, message = "Montant invalide (2 décimales maximum).")
            BigDecimal totalAmount,
            @Size(max = 255) String description) {
    }

    public record PaymentRequest(
            @NotNull(message = "Le montant est obligatoire.")
            @DecimalMin(value = "0.01", message = "Le montant doit être strictement positif.")
            @Digits(integer = 8, fraction = 2, message = "Montant invalide (2 décimales maximum).")
            BigDecimal amount,
            @NotNull(message = "Le moyen de paiement est obligatoire.") PaymentMethod method,
            /* Référence libre. Refuse toute suite de 13 à 19 chiffres (numéro de carte probable). */
            @Size(max = 100)
            @Pattern(regexp = "^(?!.*\\d{13,19}).*$",
                    message = "Ne saisissez jamais de numéro de carte bancaire : utilisez le n° de ticket TPE.")
            String reference) {
    }

    public record PaymentResponse(Long id, BigDecimal amount, PaymentMethod method, String reference,
                                  LocalDateTime paidAt, String receivedBy) {

        public static PaymentResponse from(Payment p) {
            return new PaymentResponse(p.getId(), p.getAmount(), p.getMethod(), p.getReference(), p.getPaidAt(),
                    p.getReceivedBy() == null ? null : p.getReceivedBy().getFullName());
        }
    }

    public record InvoiceResponse(Long id, String number, Long patientId, String patientName, Long doctorId,
                                  String doctorName, Long consultationId, LocalDate invoiceDate, String description,
                                  BigDecimal totalAmount, BigDecimal paidAmount, BigDecimal remainingAmount,
                                  InvoiceStatus status, String currency, List<PaymentResponse> payments,
                                  LocalDateTime createdAt) {

        public static InvoiceResponse from(Invoice i, List<PaymentResponse> payments) {
            return new InvoiceResponse(i.getId(), i.getNumber(), i.getPatient().getId(), i.getPatient().getFullName(),
                    i.getDoctor() == null ? null : i.getDoctor().getId(),
                    i.getDoctor() == null ? null : i.getDoctor().getFullName(),
                    i.getConsultation() == null ? null : i.getConsultation().getId(), i.getInvoiceDate(),
                    i.getDescription(), i.getTotalAmount(), i.getPaidAmount(), i.getRemainingAmount(), i.getStatus(),
                    "MAD", payments, i.getCreatedAt());
        }
    }
}
