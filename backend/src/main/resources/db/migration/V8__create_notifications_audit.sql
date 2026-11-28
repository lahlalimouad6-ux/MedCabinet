-- =====================================================================
-- V8 : notifications internes et journal d'audit
-- =====================================================================

CREATE TABLE notifications (
    id                      BIGINT       NOT NULL AUTO_INCREMENT,
    user_id                 BIGINT       NOT NULL,
    type                    VARCHAR(40)  NOT NULL,
    title                   VARCHAR(150) NOT NULL,
    message                 VARCHAR(500) NOT NULL,
    related_entity_type     VARCHAR(40)  NULL,
    related_entity_id       BIGINT       NULL,
    read_at                 DATETIME(6)  NULL,
    created_at              DATETIME(6)  NOT NULL,
    updated_at              DATETIME(6)  NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT fk_notifications_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE RESTRICT,
    CONSTRAINT ck_notifications_type CHECK (type IN (
        'APPOINTMENT_REQUESTED', 'APPOINTMENT_CONFIRMED', 'APPOINTMENT_CANCELLED',
        'APPOINTMENT_UPDATED', 'APPOINTMENT_REMINDER', 'PRESCRIPTION_ISSUED', 'INVOICE_AVAILABLE'))
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE INDEX ix_notifications_user ON notifications (user_id, read_at, created_at);
CREATE INDEX ix_notifications_related ON notifications (type, related_entity_id);

-- Journal des actions sensibles. Jamais modifié ni supprimé par l'application.
-- actor_id NULL = action du système (tâche planifiée, initialisation).
CREATE TABLE audit_logs (
    id              BIGINT       NOT NULL AUTO_INCREMENT,
    actor_id        BIGINT       NULL,
    actor_role      VARCHAR(20)  NULL,
    action          VARCHAR(30)  NOT NULL,
    entity_type     VARCHAR(40)  NOT NULL,
    entity_id       BIGINT       NULL,
    details         TEXT         NULL,
    ip_address      VARCHAR(45)  NULL,
    created_at      DATETIME(6)  NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT fk_audit_logs_actor FOREIGN KEY (actor_id) REFERENCES users (id) ON DELETE RESTRICT
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE INDEX ix_audit_logs_entity ON audit_logs (entity_type, entity_id);
CREATE INDEX ix_audit_logs_actor ON audit_logs (actor_id, created_at);
CREATE INDEX ix_audit_logs_created ON audit_logs (created_at);
