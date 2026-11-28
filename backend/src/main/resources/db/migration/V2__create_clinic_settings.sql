-- =====================================================================
-- V2 : paramètres du cabinet (ligne unique) et séquences de numérotation
-- =====================================================================

CREATE TABLE clinic_settings (
    id                          BIGINT        NOT NULL,
    clinic_name                 VARCHAR(150)  NOT NULL,
    address                     VARCHAR(255)  NULL,
    phone                       VARCHAR(20)   NULL,
    email                       VARCHAR(150)  NULL,
    patient_cancel_min_hours    INT           NOT NULL DEFAULT 24,
    default_consultation_fee    DECIMAL(10,2) NOT NULL DEFAULT 250.00,
    created_at                  DATETIME(6)   NOT NULL,
    updated_at                  DATETIME(6)   NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT ck_clinic_settings_single CHECK (id = 1),
    CONSTRAINT ck_clinic_settings_cancel CHECK (patient_cancel_min_hours BETWEEN 0 AND 168),
    CONSTRAINT ck_clinic_settings_fee CHECK (default_consultation_fee >= 0)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

INSERT INTO clinic_settings (id, clinic_name, address, phone, email, patient_cancel_min_hours,
                             default_consultation_fee, created_at, updated_at)
VALUES (1, 'Cabinet MediCabinet', NULL, NULL, NULL, 24, 250.00, NOW(6), NOW(6));

-- Numérotation séquentielle sans trou par type de document et par année.
-- La ligne est verrouillée (SELECT ... FOR UPDATE) lors de l'attribution d'un numéro.
CREATE TABLE document_sequences (
    doc_type    VARCHAR(20) NOT NULL,
    seq_year    INT         NOT NULL,
    last_value  INT         NOT NULL DEFAULT 0,
    PRIMARY KEY (doc_type, seq_year),
    CONSTRAINT ck_document_sequences_type CHECK (doc_type IN ('INVOICE', 'PRESCRIPTION'))
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;
