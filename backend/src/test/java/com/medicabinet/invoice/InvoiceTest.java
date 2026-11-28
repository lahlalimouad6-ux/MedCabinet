package com.medicabinet.invoice;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.medicabinet.exception.ApiException;
import java.math.BigDecimal;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

/**
 * Règles de calcul des factures : reste à payer et statut toujours déduits des montants.
 */
class InvoiceTest {

    private Invoice invoice;

    @BeforeEach
    void setUp() {
        invoice = new Invoice();
        invoice.changeTotal(new BigDecimal("300.00"));
    }

    @Test
    @DisplayName("Nouvelle facture : UNPAID, reste = total")
    void newInvoiceIsUnpaid() {
        assertThat(invoice.getStatus()).isEqualTo(InvoiceStatus.UNPAID);
        assertThat(invoice.getRemainingAmount()).isEqualByComparingTo("300.00");
    }

    @Test
    @DisplayName("Paiement partiel : PARTIALLY_PAID et reste à payer recalculé")
    void partialPayment() {
        invoice.applyPayment(new BigDecimal("120.50"));
        assertThat(invoice.getStatus()).isEqualTo(InvoiceStatus.PARTIALLY_PAID);
        assertThat(invoice.getPaidAmount()).isEqualByComparingTo("120.50");
        assertThat(invoice.getRemainingAmount()).isEqualByComparingTo("179.50");
    }

    @Test
    @DisplayName("Plusieurs paiements jusqu'au solde : PAID")
    void fullPaymentInSeveralSteps() {
        invoice.applyPayment(new BigDecimal("100"));
        invoice.applyPayment(new BigDecimal("200"));
        assertThat(invoice.getStatus()).isEqualTo(InvoiceStatus.PAID);
        assertThat(invoice.getRemainingAmount()).isEqualByComparingTo("0");
    }

    @Test
    @DisplayName("Paiement supérieur au reste : refusé, montants inchangés")
    void overpaymentRejected() {
        invoice.applyPayment(new BigDecimal("250"));
        assertThatThrownBy(() -> invoice.applyPayment(new BigDecimal("50.01")))
                .isInstanceOf(ApiException.class)
                .extracting("code").isEqualTo("PAYMENT_EXCEEDS_REMAINING");
        assertThat(invoice.getPaidAmount()).isEqualByComparingTo("250");
        assertThat(invoice.getStatus()).isEqualTo(InvoiceStatus.PARTIALLY_PAID);
    }

    @Test
    @DisplayName("Paiement nul ou négatif : refusé")
    void nonPositivePaymentRejected() {
        assertThatThrownBy(() -> invoice.applyPayment(BigDecimal.ZERO)).isInstanceOf(ApiException.class);
        assertThatThrownBy(() -> invoice.applyPayment(new BigDecimal("-10"))).isInstanceOf(ApiException.class);
    }

    @Test
    @DisplayName("Facture soldée : tout nouveau paiement est refusé")
    void paidInvoiceRejectsPayment() {
        invoice.applyPayment(new BigDecimal("300"));
        assertThatThrownBy(() -> invoice.applyPayment(new BigDecimal("1")))
                .isInstanceOf(ApiException.class)
                .extracting("code").isEqualTo("INVOICE_ALREADY_PAID");
    }

    @Test
    @DisplayName("Montant total figé après le premier paiement")
    void totalLockedAfterPayment() {
        invoice.changeTotal(new BigDecimal("350"));
        invoice.applyPayment(new BigDecimal("50"));
        assertThatThrownBy(() -> invoice.changeTotal(new BigDecimal("400")))
                .isInstanceOf(ApiException.class)
                .extracting("code").isEqualTo("INVOICE_HAS_PAYMENTS");
        assertThat(invoice.getTotalAmount()).isEqualByComparingTo("350");
    }
}
