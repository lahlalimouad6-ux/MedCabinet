-- =====================================================================
-- V3 : médecins, horaires hebdomadaires et indisponibilités
-- =====================================================================

CREATE TABLE doctors (
    id                          BIGINT        NOT NULL AUTO_INCREMENT,
    user_id                     BIGINT        NOT NULL,
    specialty                   VARCHAR(100)  NOT NULL,
    license_number              VARCHAR(50)   NOT NULL,
    consultation_duration_min   INT           NOT NULL DEFAULT 30,
    consultation_fee            DECIMAL(10,2) NOT NULL DEFAULT 250.00,
    active                      BOOLEAN       NOT NULL DEFAULT TRUE,
    created_at                  DATETIME(6)   NOT NULL,
    updated_at                  DATETIME(6)   NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT uk_doctors_user UNIQUE (user_id),
    CONSTRAINT uk_doctors_license UNIQUE (license_number),
    CONSTRAINT fk_doctors_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE RESTRICT,
    CONSTRAINT ck_doctors_duration CHECK (consultation_duration_min BETWEEN 5 AND 240),
    CONSTRAINT ck_doctors_fee CHECK (consultation_fee >= 0)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE INDEX ix_doctors_specialty ON doctors (specialty);

-- day_of_week : 1 = lundi ... 7 = dimanche (norme ISO-8601, java.time.DayOfWeek)
CREATE TABLE doctor_schedules (
    id              BIGINT      NOT NULL AUTO_INCREMENT,
    doctor_id       BIGINT      NOT NULL,
    day_of_week     INT         NOT NULL,
    start_time      TIME        NOT NULL,
    end_time        TIME        NOT NULL,
    created_at      DATETIME(6) NOT NULL,
    updated_at      DATETIME(6) NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT fk_doctor_schedules_doctor FOREIGN KEY (doctor_id) REFERENCES doctors (id) ON DELETE RESTRICT,
    CONSTRAINT ck_doctor_schedules_day CHECK (day_of_week BETWEEN 1 AND 7),
    CONSTRAINT ck_doctor_schedules_range CHECK (start_time < end_time)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE INDEX ix_doctor_schedules_doctor_day ON doctor_schedules (doctor_id, day_of_week);

CREATE TABLE doctor_unavailabilities (
    id              BIGINT       NOT NULL AUTO_INCREMENT,
    doctor_id       BIGINT       NOT NULL,
    start_at        DATETIME(6)  NOT NULL,
    end_at          DATETIME(6)  NOT NULL,
    reason          VARCHAR(255) NULL,
    created_at      DATETIME(6)  NOT NULL,
    updated_at      DATETIME(6)  NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT fk_doctor_unavailabilities_doctor FOREIGN KEY (doctor_id) REFERENCES doctors (id) ON DELETE RESTRICT,
    CONSTRAINT ck_doctor_unavailabilities_range CHECK (start_at < end_at)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE INDEX ix_doctor_unavailabilities_doctor ON doctor_unavailabilities (doctor_id, start_at, end_at);
