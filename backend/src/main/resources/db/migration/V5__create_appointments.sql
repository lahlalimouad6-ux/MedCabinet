-- =====================================================================
-- V5 : rendez-vous
-- Le non-chevauchement (médecin / patient) est garanti par le service
-- AppointmentService sous verrou pessimiste : MySQL/MariaDB ne disposent pas
-- de contrainte d'exclusion sur intervalles. Les index ci-dessous rendent
-- les requêtes de chevauchement efficaces.
-- =====================================================================

CREATE TABLE appointments (
    id                      BIGINT       NOT NULL AUTO_INCREMENT,
    patient_id              BIGINT       NOT NULL,
    doctor_id               BIGINT       NOT NULL,
    start_at                DATETIME(6)  NOT NULL,
    end_at                  DATETIME(6)  NOT NULL,
    reason                  VARCHAR(255) NOT NULL,
    status                  VARCHAR(20)  NOT NULL,
    cancellation_reason     VARCHAR(255) NULL,
    created_by              BIGINT       NULL,
    created_at              DATETIME(6)  NOT NULL,
    updated_at              DATETIME(6)  NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT fk_appointments_patient FOREIGN KEY (patient_id) REFERENCES patients (id) ON DELETE RESTRICT,
    CONSTRAINT fk_appointments_doctor FOREIGN KEY (doctor_id) REFERENCES doctors (id) ON DELETE RESTRICT,
    CONSTRAINT fk_appointments_created_by FOREIGN KEY (created_by) REFERENCES users (id) ON DELETE RESTRICT,
    CONSTRAINT ck_appointments_range CHECK (start_at < end_at),
    CONSTRAINT ck_appointments_status CHECK (status IN ('PENDING', 'CONFIRMED', 'CANCELLED', 'COMPLETED', 'NO_SHOW'))
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE INDEX ix_appointments_doctor_time ON appointments (doctor_id, start_at, end_at);
CREATE INDEX ix_appointments_patient_time ON appointments (patient_id, start_at, end_at);
CREATE INDEX ix_appointments_status_time ON appointments (status, start_at);
