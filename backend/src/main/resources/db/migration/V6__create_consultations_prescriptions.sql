-- =====================================================================
-- V6 : consultations, ordonnances et lignes d'ordonnance
-- =====================================================================

CREATE TABLE consultations (
    id                      BIGINT       NOT NULL AUTO_INCREMENT,
    patient_id              BIGINT       NOT NULL,
    doctor_id               BIGINT       NOT NULL,
    appointment_id          BIGINT       NULL,
    consultation_date       DATETIME(6)  NOT NULL,
    reason                  VARCHAR(255) NOT NULL,
    symptoms                TEXT         NULL,
    diagnosis               TEXT         NULL,
    observations            TEXT         NULL,
    recommended_treatment   TEXT         NULL,
    private_notes           TEXT         NULL,
    status                  VARCHAR(20)  NOT NULL,
    completed_at            DATETIME(6)  NULL,
    created_at              DATETIME(6)  NOT NULL,
    updated_at              DATETIME(6)  NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT uk_consultations_appointment UNIQUE (appointment_id),
    CONSTRAINT fk_consultations_patient FOREIGN KEY (patient_id) REFERENCES patients (id) ON DELETE RESTRICT,
    CONSTRAINT fk_consultations_doctor FOREIGN KEY (doctor_id) REFERENCES doctors (id) ON DELETE RESTRICT,
    CONSTRAINT fk_consultations_appointment FOREIGN KEY (appointment_id) REFERENCES appointments (id) ON DELETE RESTRICT,
    CONSTRAINT ck_consultations_status CHECK (status IN ('IN_PROGRESS', 'COMPLETED'))
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE INDEX ix_consultations_patient_date ON consultations (patient_id, consultation_date);
CREATE INDEX ix_consultations_doctor_date ON consultations (doctor_id, consultation_date);

CREATE TABLE prescriptions (
    id                  BIGINT      NOT NULL AUTO_INCREMENT,
    number              VARCHAR(20) NOT NULL,
    patient_id          BIGINT      NOT NULL,
    doctor_id           BIGINT      NOT NULL,
    consultation_id     BIGINT      NOT NULL,
    prescription_date   DATE        NOT NULL,
    recommendations     TEXT        NULL,
    status              VARCHAR(20) NOT NULL,
    issued_at           DATETIME(6) NULL,
    created_at          DATETIME(6) NOT NULL,
    updated_at          DATETIME(6) NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT uk_prescriptions_number UNIQUE (number),
    CONSTRAINT fk_prescriptions_patient FOREIGN KEY (patient_id) REFERENCES patients (id) ON DELETE RESTRICT,
    CONSTRAINT fk_prescriptions_doctor FOREIGN KEY (doctor_id) REFERENCES doctors (id) ON DELETE RESTRICT,
    CONSTRAINT fk_prescriptions_consultation FOREIGN KEY (consultation_id) REFERENCES consultations (id) ON DELETE RESTRICT,
    CONSTRAINT ck_prescriptions_status CHECK (status IN ('DRAFT', 'ISSUED', 'CANCELLED'))
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE INDEX ix_prescriptions_patient ON prescriptions (patient_id, prescription_date);
CREATE INDEX ix_prescriptions_consultation ON prescriptions (consultation_id);

-- Les lignes font partie intégrante de l'ordonnance (composition) : c'est la seule
-- suppression en cascade du schéma, elle ne concerne jamais un dossier médical.
CREATE TABLE prescription_items (
    id                  BIGINT       NOT NULL AUTO_INCREMENT,
    prescription_id     BIGINT       NOT NULL,
    medication_name     VARCHAR(150) NOT NULL,
    dosage              VARCHAR(100) NOT NULL,
    frequency           VARCHAR(100) NOT NULL,
    duration            VARCHAR(100) NOT NULL,
    instructions        VARCHAR(255) NULL,
    position            INT          NOT NULL,
    created_at          DATETIME(6)  NOT NULL,
    updated_at          DATETIME(6)  NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT fk_prescription_items_prescription FOREIGN KEY (prescription_id)
        REFERENCES prescriptions (id) ON DELETE CASCADE
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE INDEX ix_prescription_items_prescription ON prescription_items (prescription_id, position);
