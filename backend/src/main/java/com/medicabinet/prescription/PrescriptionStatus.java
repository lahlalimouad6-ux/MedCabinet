package com.medicabinet.prescription;

/**
 * DRAFT : en rédaction, modifiable. ISSUED : remise au patient, figée.
 * CANCELLED : annulée (une ordonnance émise n'est jamais réécrite, elle est annulée puis remplacée).
 */
public enum PrescriptionStatus {
    DRAFT,
    ISSUED,
    CANCELLED
}
