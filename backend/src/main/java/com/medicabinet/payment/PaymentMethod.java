package com.medicabinet.payment;

/**
 * Moyens de paiement. Pour CARD, seul le fait du paiement est enregistré :
 * aucune donnée de carte bancaire n'est stockée.
 */
public enum PaymentMethod {
    CASH,
    CARD,
    OTHER
}
