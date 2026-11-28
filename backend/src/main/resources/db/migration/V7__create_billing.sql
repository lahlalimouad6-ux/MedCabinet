-- =====================================================================
-- V7 : factures et paiements (devise : dirham marocain, MAD)
-- Aucune donnée de carte bancaire n'est stockée : seulement le moyen
-- de paiement et une référence libre (ex. numéro de ticket TPE).
-- =====================================================================

CREATE TABLE invoices (
    id                  BIGINT        NOT NULL AUTO_INCREMENT,
    number              VARCHAR(20)   NOT NULL,
    patient_id          BIGINT        NOT NULL,
    doctor_id           BIGINT        NULL,
    consultation_id     BIGINT        NULL,
    invoice_date        DATE          NOT NULL,
    description         VARCHAR(255)  NULL,
    total_amount        DECIMAL(10,2) NOT NULL,
    paid_amount         DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    status              VARCHAR(20)   NOT NULL,
    created_by          BIGINT        NULL,
    created_at          DATETIME(6)   NOT NULL,
    updated_at          DATETIME(6)   NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT uk_invoices_number UNIQUE (number),
    CONSTRAINT uk_invoices_consultation UNIQUE (consultation_id),
    CONSTRAINT fk_invoices_patient FOREIGN KEY (patient_id) REFERENCES patients (id) ON DELETE RESTRICT,
    CONSTRAINT fk_invoices_doctor FOREIGN KEY (doctor_id) REFERENCES doctors (id) ON DELETE RESTRICT,
    CONSTRAINT fk_invoices_consultation FOREIGN KEY (consultation_id) REFERENCES consultations (id) ON DELETE RESTRICT,
    CONSTRAINT fk_invoices_created_by FOREIGN KEY (created_by) REFERENCES users (id) ON DELETE RESTRICT,
    CONSTRAINT ck_invoices_total CHECK (total_amount > 0),
    CONSTRAINT ck_invoices_paid CHECK (paid_amount >= 0 AND paid_amount <= total_amount),
    CONSTRAINT ck_invoices_status CHECK (status IN ('UNPAID', 'PARTIALLY_PAID', 'PAID'))
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE INDEX ix_invoices_status ON invoices (status, invoice_date);
CREATE INDEX ix_invoices_patient ON invoices (patient_id, invoice_date);
CREATE INDEX ix_invoices_doctor ON invoices (doctor_id, invoice_date);

CREATE TABLE payments (
    id              BIGINT        NOT NULL AUTO_INCREMENT,
    invoice_id      BIGINT        NOT NULL,
    amount          DECIMAL(10,2) NOT NULL,
    method          VARCHAR(10)   NOT NULL,
    reference       VARCHAR(100)  NULL,
    paid_at         DATETIME(6)   NOT NULL,
    received_by     BIGINT        NULL,
    created_at      DATETIME(6)   NOT NULL,
    updated_at      DATETIME(6)   NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT fk_payments_invoice FOREIGN KEY (invoice_id) REFERENCES invoices (id) ON DELETE RESTRICT,
    CONSTRAINT fk_payments_received_by FOREIGN KEY (received_by) REFERENCES users (id) ON DELETE RESTRICT,
    CONSTRAINT ck_payments_amount CHECK (amount > 0),
    CONSTRAINT ck_payments_method CHECK (method IN ('CASH', 'CARD', 'OTHER'))
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE INDEX ix_payments_invoice ON payments (invoice_id);
CREATE INDEX ix_payments_paid_at ON payments (paid_at);
