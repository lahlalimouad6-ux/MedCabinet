package com.medicabinet.audit;

/**
 * Actions journalisées.
 */
public enum AuditAction {
    LOGIN,
    LOGIN_FAILED,
    LOGOUT,
    PASSWORD_CHANGED,
    PASSWORD_RESET,
    TOKEN_REUSE_DETECTED,
    CREATE,
    UPDATE,
    AMEND,
    STATUS_CHANGE,
    ARCHIVE,
    DELETE,
    READ_MEDICAL,
    PAYMENT
}
