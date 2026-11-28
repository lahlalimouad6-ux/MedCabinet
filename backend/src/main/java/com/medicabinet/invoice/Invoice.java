package com.medicabinet.invoice;

import com.medicabinet.common.BaseEntity;
import com.medicabinet.consultation.Consultation;
import com.medicabinet.doctor.Doctor;
import com.medicabinet.exception.ApiException;
import com.medicabinet.patient.Patient;
import com.medicabinet.user.User;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.OneToOne;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.LocalDate;
import lombok.AccessLevel;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

/**
 * Facture en dirhams (MAD). Le montant payé et le statut ne sont modifiés que par
 * {@link #applyPayment(BigDecimal)} et {@link #changeTotal(BigDecimal)}.
 */
@Entity
@Table(name = "invoices")
@Getter
@Setter
@NoArgsConstructor
public class Invoice extends BaseEntity {

    @Column(nullable = false, length = 20, updatable = false)
    private String number;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "patient_id", nullable = false)
    private Patient patient;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "doctor_id")
    private Doctor doctor;

    @OneToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "consultation_id", unique = true)
    private Consultation consultation;

    @Column(name = "invoice_date", nullable = false)
    private LocalDate invoiceDate;

    @Column(length = 255)
    private String description;

    @Setter(AccessLevel.NONE)
    @Column(name = "total_amount", nullable = false, precision = 10, scale = 2)
    private BigDecimal totalAmount;

    @Setter(AccessLevel.NONE)
    @Column(name = "paid_amount", nullable = false, precision = 10, scale = 2)
    private BigDecimal paidAmount = BigDecimal.ZERO.setScale(2);

    @Setter(AccessLevel.NONE)
    @Enumerated(EnumType.STRING)
    @JdbcTypeCode(SqlTypes.VARCHAR)
    @Column(nullable = false, length = 20)
    private InvoiceStatus status = InvoiceStatus.UNPAID;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "created_by")
    private User createdBy;

    public BigDecimal getRemainingAmount() {
        return totalAmount.subtract(paidAmount);
    }

    /** Modification du montant total : interdite dès qu'un paiement a été enregistré. */
    public void changeTotal(BigDecimal newTotal) {
        if (newTotal == null || newTotal.signum() <= 0) {
            throw ApiException.businessRule("INVALID_AMOUNT", "Le montant total doit être strictement positif.");
        }
        if (paidAmount.signum() > 0 && newTotal.compareTo(totalAmount) != 0) {
            throw ApiException.businessRule("INVOICE_HAS_PAYMENTS",
                    "Le montant d'une facture ne peut plus être modifié après un paiement.");
        }
        this.totalAmount = newTotal.setScale(2, java.math.RoundingMode.HALF_UP);
        this.status = InvoiceStatus.from(totalAmount, paidAmount);
    }

    /** Applique un paiement : montant strictement positif et au plus égal au reste à payer. */
    public void applyPayment(BigDecimal amount) {
        if (amount == null || amount.signum() <= 0) {
            throw ApiException.businessRule("INVALID_AMOUNT", "Le montant du paiement doit être strictement positif.");
        }
        if (status == InvoiceStatus.PAID) {
            throw ApiException.businessRule("INVOICE_ALREADY_PAID", "Cette facture est déjà entièrement payée.");
        }
        if (amount.compareTo(getRemainingAmount()) > 0) {
            throw ApiException.businessRule("PAYMENT_EXCEEDS_REMAINING",
                    "Le paiement (" + amount + " DH) dépasse le reste à payer (" + getRemainingAmount() + " DH).");
        }
        this.paidAmount = paidAmount.add(amount).setScale(2, java.math.RoundingMode.HALF_UP);
        this.status = InvoiceStatus.from(totalAmount, paidAmount);
    }
}
