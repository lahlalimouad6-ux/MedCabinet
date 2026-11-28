-- =====================================================================
-- V4 : patients et dossiers médicaux
-- Un dossier patient peut exister sans compte utilisateur (user_id NULL).
-- Archivage logique via archived_at : aucune suppression physique.
-- =====================================================================

CREATE TABLE patients (
    id                          BIGINT       NOT NULL AUTO_INCREMENT,
    user_id                     BIGINT       NULL,
    first_name                  VARCHAR(80)  NOT NULL,
    last_name                   VARCHAR(80)  NOT NULL,
    birth_date                  DATE         NOT NULL,
    gender                      VARCHAR(10)  NOT NULL,
    phone                       VARCHAR(20)  NOT NULL,
    email                       VARCHAR(150) NULL,
    address                     VARCHAR(255) NULL,
    blood_group                 VARCHAR(5)   NULL,
    emergency_contact_name      VARCHAR(120) NULL,
    emergency_contact_phone     VARCHAR(20)  NULL,
    archived_at                 DATETIME(6)  NULL,
    created_at                  DATETIME(6)  NOT NULL,
    updated_at                  DATETIME(6)  NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT uk_patients_user UNIQUE (user_id),
    CONSTRAINT fk_patients_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE RESTRICT,
    CONSTRAINT ck_patients_gender CHECK (gender IN ('MALE', 'FEMALE')),
    CONSTRAINT ck_patients_blood CHECK (blood_group IS NULL OR blood_group IN
        ('A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'))
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE INDEX ix_patients_name ON patients (last_name, first_name);
CREATE INDEX ix_patients_phone ON patients (phone);
CREATE INDEX ix_patients_email ON patients (email);
CREATE INDEX ix_patients_archived ON patients (archived_at);

CREATE TABLE medical_records (
    id                  BIGINT      NOT NULL AUTO_INCREMENT,
    patient_id          BIGINT      NOT NULL,
    allergies           TEXT        NULL,
    chronic_conditions  TEXT        NULL,
    medical_history     TEXT        NULL,
    surgical_history    TEXT        NULL,
    family_history      TEXT        NULL,
    current_treatments  TEXT        NULL,
    created_at          DATETIME(6) NOT NULL,
    updated_at          DATETIME(6) NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT uk_medical_records_patient UNIQUE (patient_id),
    CONSTRAINT fk_medical_records_patient FOREIGN KEY (patient_id) REFERENCES patients (id) ON DELETE RESTRICT
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;
