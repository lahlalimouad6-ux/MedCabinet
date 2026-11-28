# MediCabinet — Phase 1.4 : Diagrammes UML

Les diagrammes sont écrits en **Mermaid**, qui s'affiche nativement sur GitHub et dans VS Code
avec l'extension *Markdown Preview Mermaid Support*. Le diagramme de cas d'utilisation est
écrit en **PlantUML** ([uml/use-case.puml](uml/use-case.puml)), car Mermaid ne gère pas ce type de diagramme.
On peut l'exporter en PNG avec l'extension VS Code *PlantUML* ou sur plantuml.com.

## 1. Diagramme de cas d'utilisation (vue simplifiée)

Version complète : [uml/use-case.puml](uml/use-case.puml).

```mermaid
flowchart LR
    A((ADMIN)):::actor
    D((DOCTOR)):::actor
    S((SECRETARY)):::actor
    P((PATIENT)):::actor
    SYS((Planificateur)):::actor

    subgraph MediCabinet
        UC1([Se connecter / se déconnecter])
        UC2([Gérer les comptes])
        UC3([Gérer médecins et horaires])
        UC4([Paramètres du cabinet])
        UC5([Gérer les patients])
        UC6([Gérer les rendez-vous])
        UC7([Demander un rendez-vous])
        UC8([Réaliser une consultation])
        UC9([Rédiger une ordonnance])
        UC10([Consulter le dossier médical])
        UC11([Facturer / encaisser])
        UC12([Consulter ses factures et ordonnances])
        UC13([Consulter les statistiques])
        UC14([Recevoir des notifications])
        UC15([S'inscrire])
        UC16([Envoyer les rappels])
    end

    A --- UC1 & UC2 & UC3 & UC4 & UC5 & UC6 & UC11 & UC13
    D --- UC1 & UC6 & UC8 & UC9 & UC10 & UC13 & UC14
    S --- UC1 & UC5 & UC6 & UC11 & UC13 & UC14
    P --- UC15 & UC1 & UC7 & UC10 & UC12 & UC13 & UC14
    SYS --- UC16
    UC8 -. include .-> UC10
    UC9 -. extend .-> UC8

    classDef actor fill:#1976D2,color:#fff,stroke:#0D47A1
```

## 2. Diagramme de classes (domaine)

```mermaid
classDiagram
    direction LR

    class BaseEntity {
        <<abstract>>
        #Long id
        #LocalDateTime createdAt
        #LocalDateTime updatedAt
    }

    class Role {
        <<enumeration>>
        ADMIN
        DOCTOR
        SECRETARY
        PATIENT
    }
    class AppointmentStatus {
        <<enumeration>>
        PENDING
        CONFIRMED
        CANCELLED
        COMPLETED
        NO_SHOW
        +canTransitionTo(AppointmentStatus) boolean
    }
    class InvoiceStatus {
        <<enumeration>>
        UNPAID
        PARTIALLY_PAID
        PAID
    }
    class PaymentMethod {
        <<enumeration>>
        CASH
        CARD
        OTHER
    }

    class User {
        -String email
        -String passwordHash
        -Role role
        -String firstName
        -String lastName
        -String phone
        -boolean enabled
        -LocalDateTime lastLoginAt
        +fullName() String
    }
    class Doctor {
        -String specialty
        -String licenseNumber
        -int consultationDurationMin
        -BigDecimal consultationFee
        -boolean active
    }
    class DoctorSchedule {
        -DayOfWeek dayOfWeek
        -LocalTime startTime
        -LocalTime endTime
        +covers(LocalDateTime, LocalDateTime) boolean
    }
    class DoctorUnavailability {
        -LocalDateTime startAt
        -LocalDateTime endAt
        -String reason
    }
    class Patient {
        -String firstName
        -String lastName
        -LocalDate birthDate
        -Gender gender
        -String phone
        -String email
        -String address
        -String bloodGroup
        -String emergencyContactName
        -String emergencyContactPhone
        -LocalDateTime archivedAt
        +isArchived() boolean
    }
    class MedicalRecord {
        -String allergies
        -String chronicConditions
        -String medicalHistory
        -String currentTreatments
    }
    class Appointment {
        -LocalDateTime startAt
        -LocalDateTime endAt
        -String reason
        -AppointmentStatus status
        -String cancellationReason
        +changeStatus(AppointmentStatus)
        +overlaps(LocalDateTime, LocalDateTime) boolean
    }
    class Consultation {
        -LocalDateTime consultationDate
        -String reason
        -String symptoms
        -String diagnosis
        -String observations
        -String recommendedTreatment
        -String privateNotes
        -ConsultationStatus status
        +complete()
    }
    class Prescription {
        -String number
        -LocalDate prescriptionDate
        -String recommendations
        -PrescriptionStatus status
        +addItem(PrescriptionItem)
        +issue()
    }
    class PrescriptionItem {
        -String medicationName
        -String dosage
        -String frequency
        -String duration
        -String instructions
    }
    class Invoice {
        -String number
        -LocalDate invoiceDate
        -BigDecimal totalAmount
        -BigDecimal paidAmount
        -InvoiceStatus status
        +remaining() BigDecimal
        +applyPayment(BigDecimal)
    }
    class Payment {
        -BigDecimal amount
        -PaymentMethod method
        -String reference
        -LocalDateTime paidAt
    }
    class Notification {
        -NotificationType type
        -String title
        -String message
        -LocalDateTime readAt
        +markAsRead()
    }
    class RefreshToken {
        -String tokenHash
        -String familyId
        -LocalDateTime expiresAt
        -LocalDateTime revokedAt
        +isActive() boolean
    }
    class AuditLog {
        -String action
        -String entityType
        -Long entityId
        -String details
        -String ipAddress
    }

    BaseEntity <|-- User
    BaseEntity <|-- Doctor
    BaseEntity <|-- Patient
    BaseEntity <|-- Appointment
    BaseEntity <|-- Consultation
    BaseEntity <|-- Prescription
    BaseEntity <|-- Invoice
    BaseEntity <|-- Payment

    User "1" -- "0..1" Doctor : profil
    User "0..1" -- "0..1" Patient : compte
    User --> Role
    User "1" -- "*" RefreshToken
    User "1" -- "*" Notification
    User "0..1" -- "*" AuditLog : auteur
    Doctor "1" *-- "*" DoctorSchedule
    Doctor "1" *-- "*" DoctorUnavailability
    Patient "1" *-- "1" MedicalRecord
    Appointment "*" --> "1" Patient
    Appointment "*" --> "1" Doctor
    Appointment --> AppointmentStatus
    Consultation "0..1" --> "0..1" Appointment
    Consultation "*" --> "1" Patient
    Consultation "*" --> "1" Doctor
    Prescription "*" --> "1" Consultation
    Prescription "1" *-- "1..*" PrescriptionItem
    Invoice "0..1" --> "0..1" Consultation
    Invoice --> InvoiceStatus
    Invoice "1" o-- "*" Payment
    Payment --> PaymentMethod
```

## 3. Diagrammes de séquence

### 3.1 Authentification : login puis rafraîchissement transparent

```mermaid
sequenceDiagram
    autonumber
    actor U as Utilisateur
    participant F as Flutter (LoginScreen / AuthController)
    participant I as Dio AuthInterceptor
    participant S as SecureStorage
    participant A as AuthController (Spring)
    participant AS as AuthService
    participant DB as MySQL

    U->>F: email + mot de passe
    F->>A: POST /api/auth/login
    A->>AS: authenticate()
    AS->>DB: SELECT user WHERE email
    AS->>AS: BCrypt.matches() + enabled ?
    alt identifiants invalides ou compte désactivé
        AS-->>A: BadCredentials / AccountDisabled
        A-->>F: 401 INVALID_CREDENTIALS / 403 ACCOUNT_DISABLED
        F-->>U: message d'erreur
    else succès
        AS->>DB: INSERT refresh_tokens (hash SHA-256, family)
        AS-->>A: accessToken (JWT 15 min) + refreshToken + user
        A-->>F: 200 AuthResponse
        F->>S: enregistrer les tokens
        F-->>U: redirection vers le dashboard du rôle
    end

    Note over F,A: 15 minutes plus tard…
    F->>A: GET /api/appointments (JWT expiré)
    A-->>I: 401 TOKEN_EXPIRED
    I->>A: POST /api/auth/refresh {refreshToken}
    A->>AS: rotate(refreshToken)
    AS->>DB: SELECT … WHERE token_hash FOR UPDATE
    alt token déjà utilisé (réutilisation = vol présumé)
        AS->>DB: révoquer toute la famille
        A-->>I: 401 REFRESH_TOKEN_REUSED
        I->>S: effacer
        I-->>U: retour au Login « Session expirée »
    else valide
        AS->>DB: révoquer l'ancien, INSERT le nouveau
        A-->>I: 200 nouveaux tokens
        I->>S: enregistrer
        I->>A: rejouer GET /api/appointments
        A-->>F: 200 données
    end
```

### 3.2 Réservation d'un rendez-vous protégée contre la concurrence

```mermaid
sequenceDiagram
    autonumber
    actor P as Patient
    participant F as Flutter
    participant C as AppointmentController
    participant S as AppointmentService (@Transactional)
    participant G as AccessGuard
    participant DB as MySQL

    P->>F: choisit médecin + date
    F->>C: GET /api/doctors/{id}/availability?date=
    C-->>F: créneaux libres (calculés côté serveur)
    P->>F: sélectionne 10:00–10:30 + motif
    F->>C: POST /api/appointments
    C->>C: @Valid (champs obligatoires, formats)
    C->>S: create(request, currentUser)
    S->>G: le patient réserve pour lui-même ?
    S->>S: RDV-4 : start > maintenant ?
    S->>DB: SELECT doctor WHERE id FOR UPDATE (verrou)
    Note right of DB: une 2e réservation sur le même<br/>médecin attend ici
    S->>DB: SELECT patient WHERE id FOR UPDATE
    S->>DB: RDV-3 : créneau inclus dans doctor_schedules et hors absences ?
    S->>DB: RDV-1 : chevauchement médecin (PENDING, CONFIRMED) ?
    S->>DB: RDV-2 : chevauchement patient ?
    alt règle violée
        S-->>C: BusinessRule / ConflictException
        C-->>F: 409 APPOINTMENT_CONFLICT (ou 422)
        F-->>P: « Ce créneau n'est plus disponible »
    else OK
        S->>DB: INSERT appointment (PENDING)
        S->>DB: INSERT notifications (secrétariat + médecin)
        S->>DB: INSERT audit_logs
        S-->>C: AppointmentResponse
        Note right of DB: COMMIT : libère les verrous
        C-->>F: 201 Created
        F-->>P: « Demande envoyée »
    end
```

### 3.3 Consultation, ordonnance puis facturation

```mermaid
sequenceDiagram
    autonumber
    actor D as Médecin
    actor S as Secrétaire
    participant API as API Spring
    participant DB as MySQL

    D->>API: POST /consultations {appointmentId, symptômes…}
    API->>API: le médecin est-il celui du RDV ?
    API->>DB: INSERT consultation (IN_PROGRESS) + audit
    D->>API: POST /prescriptions {consultationId, items[3]}
    API->>DB: SELECT document_sequences FOR UPDATE → ORD-2026-000046
    API->>DB: INSERT prescription + 3 prescription_items
    D->>API: PATCH /prescriptions/{id}/issue
    API->>DB: status = ISSUED, notification « nouvelle ordonnance » au patient
    D->>API: PATCH /consultations/{id}/complete
    API->>DB: consultation COMPLETED, appointment COMPLETED
    S->>API: POST /invoices {consultationId, total: 300.00}
    API->>DB: INSERT invoice FAC-2026-000120 (UNPAID) + notification patient
    S->>API: POST /invoices/{id}/payments {amount: 200.00, CASH}
    API->>DB: SELECT invoice FOR UPDATE, contrôle montant ≤ reste
    API->>DB: INSERT payment, paid_amount = 200.00 → PARTIALLY_PAID
    API-->>S: reste à payer : 100.00 DH
```
