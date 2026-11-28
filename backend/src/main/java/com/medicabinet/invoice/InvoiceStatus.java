package com.medicabinet.invoice;

import java.math.BigDecimal;

public enum InvoiceStatus {
    UNPAID,
    PARTIALLY_PAID,
    PAID;

    /** Le statut se déduit toujours des montants : il n'est jamais saisi manuellement. */
    public static InvoiceStatus from(BigDecimal total, BigDecimal paid) {
        if (paid.signum() == 0) {
            return UNPAID;
        }
        return paid.compareTo(total) >= 0 ? PAID : PARTIALLY_PAID;
    }
}
