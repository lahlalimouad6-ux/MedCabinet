# MediCabinet — Phase 1.3 : Modèle de données (MySQL 8)

Conventions retenues :

- Tables et colonnes en `snake_case`. Clés primaires `id BIGINT AUTO_INCREMENT`.
- Moteur InnoDB, `utf8mb4` / `utf8mb4_unicode_ci`.
- Colonnes `created_at` / `updated_at` (`DATETIME(6)`) sur toutes les tables.
- Enums stockés en `VARCHAR` + contrainte `CHECK` (appliquée par MySQL depuis 8.0.16), avec `@Enumerated(STRING)` côté JPA.
  Ce choix est plus facile à faire évoluer qu'un `ENUM` MySQL.
- Clés étrangères en `ON DELETE RESTRICT`. **Aucune cascade de suppression sur les données médicales.**
- Archivage logique : `patients.archived_at`, `users.enabled`, `doctors.active`.
- Montants : `DECIMAL(10,2)` en MAD.

## 1. Diagramme entité-association

```mermaid
erDiagram
    users ||--o| doctors : "profil médecin"
    users ||--o| patients : "compte patient (optionnel)"
    users ||--o{ refresh_tokens : possède
    users ||--o{ password_reset_tokens : demande
    users ||--o{ notifications : reçoit
    users ||--o{ device_tokens : enregistre
    users ||--o{ audit_logs : "auteur"

    doctors ||--o{ doctor_schedules : "horaires hebdo"
    doctors ||--o{ doctor_unavailabilities : "absences"
    doctors ||--o{ appointments : reçoit
    doctors ||--o{ consultations : réalise
    doctors ||--o{ prescriptions : prescrit
    doctors ||--o{ invoices : concerne

    patients ||--|| medical_records : "a un"
    patients ||--o{ appointments : prend
    patients ||--o{ consultations : "est consulté"
    patients ||--o{ prescriptions : reçoit
    patients ||--o{ invoices : "est facturé"

    appointments ||--o| consultations : "donne lieu à"
    consultations ||--o{ prescriptions : génère
    consultations ||--o| invoices : "est facturée"
    prescriptions ||--|{ prescription_items : contient
    invoices ||--o{ payments : "réglée par"
    users ||--o{ payments : "encaisse"

    users {
        bigint id PK
        varchar email UK
        varchar password_hash
        varchar role "ADMIN|DOCTOR|SECRETARY|PATIENT"
        varchar first_name
        varchar last_name
        varchar phone
        boolean enabled
        datetime last_login_at
    }
    doctors {
        bigint id PK
        bigint user_id FK,UK
        varchar specialty
        varchar license_number UK
        smallint consultation_duration_min
        decimal consultation_fee
        boolean active
    }
    doctor_schedules {
        bigint id PK
        bigint doctor_id FK
        tinyint day_of_week "1=lundi..7"
        time start_time
        time end_time
    }
    doctor_unavailabilities {
        bigint id PK
        bigint doctor_id FK
        datetime start_at
        datetime end_at
        varchar reason
    }
    patients {
        bigint id PK
        bigint user_id FK,UK "nullable"
        varchar first_name
        varchar last_name
        date birth_date
        varchar gender "MALE|FEMALE"
        varchar phone
        varchar email
        varchar address
        varchar blood_group "nullable"
        varchar emergency_contact_name
        varchar emergency_contact_phone
        datetime archived_at "nullable"
    }
    medical_records {
        bigint id PK
        bigint patient_id FK,UK
        text allergies
        text chronic_conditions
        text medical_history
        text surgical_history
        text family_history
        text current_treatments
    }
    appointments {
        bigint id PK
        bigint patient_id FK
        bigint doctor_id FK
        datetime start_at
        datetime end_at
        varchar reason
        varchar status
        bigint created_by FK
        varchar cancellation_reason
    }
    consultations {
        bigint id PK
        bigint patient_id FK
        bigint doctor_id FK
        bigint appointment_id FK,UK "nullable"
        datetime consultation_date
        varchar reason
        text symptoms
        text diagnosis
        text observations
        text recommended_treatment
        text private_notes "invisible au patient"
        varchar status "IN_PROGRESS|COMPLETED"
    }
    prescriptions {
        bigint id PK
        varchar number UK "ORD-AAAA-NNNNNN"
        bigint patient_id FK
        bigint doctor_id FK
        bigint consultation_id FK
        date prescription_date
        text recommendations
        varchar status "DRAFT|ISSUED|CANCELLED"
    }
    prescription_items {
        bigint id PK
        bigint prescription_id FK
        varchar medication_name
        varchar dosage
        varchar frequency
        varchar duration
        varchar instructions
        smallint position
    }
    invoices {
        bigint id PK
        varchar number UK "FAC-AAAA-NNNNNN"
        bigint patient_id FK
        bigint doctor_id FK
        bigint consultation_id FK,UK "nullable"
        date invoice_date
        decimal total_amount
        decimal paid_amount
        varchar status "UNPAID|PARTIALLY_PAID|PAID"
        varchar description
    }
    payments {
        bigint id PK
        bigint invoice_id FK
        decimal amount
        varchar method "CASH|CARD|OTHER"
        varchar reference "ticket TPE, pas de n° carte"
        datetime paid_at
        bigint received_by FK
    }
    notifications {
        bigint id PK
        bigint user_id FK
        varchar type
        varchar title
        varchar message
        varchar related_entity_type
        bigint related_entity_id
        datetime read_at "nullable"
    }
    refresh_tokens {
        bigint id PK
        bigint user_id FK
        char token_hash UK "SHA-256"
        char family_id
        datetime expires_at
        datetime revoked_at
        bigint replaced_by_id
        varchar device_info
    }
    password_reset_tokens {
        bigint id PK
        bigint user_id FK
        char token_hash UK
        datetime expires_at
        datetime used_at
    }
    device_tokens {
        bigint id PK
        bigint user_id FK
        varchar fcm_token UK
        varchar platform
    }
    audit_logs {
        bigint id PK
        bigint actor_id FK "nullable (système)"
        varchar actor_role
        varchar action "CREATE|UPDATE|READ_MEDICAL|DELETE|LOGIN..."
        varchar entity_type
        bigint entity_id
        json details
        varchar ip_address
        datetime created_at
    }
    clinic_settings {
        bigint id PK "ligne unique id=1"
        varchar clinic_name
        varchar address
        varchar phone
        varchar email
        smallint patient_cancel_min_hours
        decimal default_consultation_fee
    }
    document_sequences {
        varchar doc_type PK "INVOICE|PRESCRIPTION"
        smallint year PK
        int last_value
    }
```

## 2. Explication des relations

| Relation | Cardinalité | Explication et choix |
|---|---|---|
| `users` → `doctors` | 1 – 0..1 | Le compte porte l'authentification et l'identité. `doctors` porte les données professionnelles. `user_id` est `UNIQUE`. |
| `users` → `patients` | 0..1 – 0..1 | Un dossier patient **peut exister sans compte** (créé à l'accueil). Il porte donc sa propre identité (nom, téléphone…). `user_id` est nullable et `UNIQUE`. |
| Secrétaires / administrateurs | — | Pas de table dédiée : ce sont des `users` avec `role = SECRETARY` ou `ADMIN`, car ils n'ont pas d'attribut propre. |
| `doctors` → `doctor_schedules` | 1 – n | Horaires hebdomadaires récurrents. Plusieurs plages par jour sont possibles (ex. 09:00–12:00 et 14:00–18:00). `CHECK (start_time < end_time)`. |
| `doctors` → `doctor_unavailabilities` | 1 – n | Congés et absences ponctuelles, qui excluent des créneaux. |
| `patients` → `medical_records` | 1 – 1 | Créé automatiquement avec le patient. Contient les informations médicales permanentes. |
| `appointments` | n – 1 patient, n – 1 médecin | Index composites `(doctor_id, start_at, end_at)` et `(patient_id, start_at, end_at)` pour les contrôles de chevauchement. |
| `appointments` → `consultations` | 1 – 0..1 | `consultations.appointment_id` est `UNIQUE` et nullable (urgence sans RDV). |
| `consultations` → `prescriptions` | 1 – 0..n | Une consultation peut produire plusieurs ordonnances (ex. traitement et analyses). |
| `prescriptions` → `prescription_items` | 1 – 1..n | Lignes de médicaments. **Seule cascade autorisée** : les lignes font partie de l'ordonnance (composition UML) et n'existent pas seules. |
| `consultations` → `invoices` | 1 – 0..1 | `consultation_id` est `UNIQUE` et nullable (acte facturé hors consultation possible). |
| `invoices` → `payments` | 1 – 0..n | `paid_amount` est mis à jour dans la même transaction que l'insertion du paiement, sous verrou. `CHECK (paid_amount <= total_amount)`. |
| `notifications`, `refresh_tokens`, `device_tokens` | n – 1 user | Données techniques liées au compte. |
| `audit_logs` → `users` | n – 0..1 | `actor_id` nullable pour les actions système (planificateur). Le journal n'est jamais modifié ni supprimé par l'application. |

## 3. Index et contraintes principaux

| Table | Contraintes et index |
|---|---|
| `users` | `UNIQUE(email)`, `INDEX(role, enabled)`, `CHECK role IN (...)` |
| `doctors` | `UNIQUE(user_id)`, `UNIQUE(license_number)`, `INDEX(specialty)`, `CHECK consultation_duration_min BETWEEN 5 AND 240` |
| `doctor_schedules` | `INDEX(doctor_id, day_of_week)`, `CHECK day_of_week BETWEEN 1 AND 7`, `CHECK start_time < end_time` |
| `patients` | `UNIQUE(user_id)`, `INDEX(last_name, first_name)`, `INDEX(phone)`, `INDEX(email)`, `INDEX(archived_at)` |
| `appointments` | `INDEX(doctor_id, start_at, end_at)`, `INDEX(patient_id, start_at, end_at)`, `INDEX(status, start_at)`, `CHECK start_at < end_at` |
| `consultations` | `UNIQUE(appointment_id)`, `INDEX(patient_id, consultation_date)`, `INDEX(doctor_id, consultation_date)` |
| `prescriptions` | `UNIQUE(number)`, `INDEX(patient_id)`, `INDEX(consultation_id)` |
| `invoices` | `UNIQUE(number)`, `UNIQUE(consultation_id)`, `INDEX(status)`, `INDEX(patient_id)`, `CHECK total_amount > 0`, `CHECK paid_amount BETWEEN 0 AND total_amount` |
| `payments` | `INDEX(invoice_id)`, `CHECK amount > 0`, `CHECK method IN ('CASH','CARD','OTHER')` |
| `notifications` | `INDEX(user_id, read_at, created_at)` |
| `refresh_tokens` | `UNIQUE(token_hash)`, `INDEX(user_id)`, `INDEX(family_id)` |
| `audit_logs` | `INDEX(entity_type, entity_id)`, `INDEX(actor_id, created_at)` |

## 4. Plan des migrations Flyway

| Fichier | Contenu |
|---|---|
| `V1__create_users_and_auth.sql` | `users`, `refresh_tokens`, `password_reset_tokens`, `device_tokens` |
| `V2__create_clinic_settings.sql` | `clinic_settings` + ligne par défaut, `document_sequences` |
| `V3__create_doctors.sql` | `doctors`, `doctor_schedules`, `doctor_unavailabilities` |
| `V4__create_patients.sql` | `patients`, `medical_records` |
| `V5__create_appointments.sql` | `appointments` |
| `V6__create_consultations_prescriptions.sql` | `consultations`, `prescriptions`, `prescription_items` |
| `V7__create_billing.sql` | `invoices`, `payments` |
| `V8__create_notifications_audit.sql` | `notifications`, `audit_logs` |
Les données **fictives** de démonstration (3 médecins, 1 secrétaire, 12 patients, environ 4 mois
d'historique) sont insérées au démarrage en profil `dev` par `DemoDataSeeder`, une classe Java,
plutôt que par un script SQL. Les mots de passe sont ainsi hachés avec BCrypt à l'exécution, et
aucun hachage n'est figé dans le dépôt. Les emails sont en `@demo.medicabinet.ma` et les noms portent
la mention « démo ». Les identifiants sont listés dans [backend/README.md](../../backend/README.md).

> Implémentation : la base cible est **MariaDB 10.6 (XAMPP)**. Les migrations utilisent uniquement
> une syntaxe commune à MySQL 8.0.16+ et MariaDB 10.6+. Les clés primaires ne sont pas nommées,
> car les deux SGBD ignorent ces noms.
