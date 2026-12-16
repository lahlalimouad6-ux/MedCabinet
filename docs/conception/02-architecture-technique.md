# MediCabinet — Phase 1.2 : Architecture technique

## 1. Vue d'ensemble

```mermaid
flowchart LR
    subgraph Mobile["Application Flutter (Web Chrome / Android / iOS)"]
        UI["Écrans Material 3"] --> ST["État : Riverpod"]
        ST --> REPO["Repositories"]
        REPO --> API["ApiClient (Dio + intercepteurs)"]
        SEC["flutter_secure_storage<br/>(access + refresh token)"] <--> API
        PDFG["pdf / printing<br/>(rendu PDF)"]
    end

    subgraph Backend["Spring Boot (Java 21) :8080"]
        FIL["JwtAuthenticationFilter"] --> CTRL["Controllers REST /api/**"]
        CTRL --> SRV["Services (@Transactional, règles métier, contrôles d'accès)"]
        SRV --> JPA["Repositories Spring Data JPA"]
        SRV --> AUD["AuditService"]
        SCH["Tâches @Scheduled<br/>(rappels, purge tokens)"] --> SRV
        SWG["springdoc OpenAPI<br/>/swagger-ui.html"]
    end

    DB[("MySQL 8<br/>schéma medicabinet<br/>migrations Flyway")]
    FCM["Firebase Cloud Messaging<br/>(optionnel, désactivé par défaut)"]

    API -- "HTTPS / JSON + Bearer JWT" --> FIL
    JPA --> DB
    SRV -. optionnel .-> FCM
```

Flutter ne communique **jamais** directement avec MySQL. Le seul point d'entrée est l'API REST.

## 2. Choix techniques justifiés

| Sujet | Choix | Justification |
|---|---|---|
| Gestion d'état Flutter | **Riverpod** (`flutter_riverpod`, sans génération de code) | Typage fort, pas de dépendance au `BuildContext`, injection de dépendances intégrée (ApiClient, repositories), facile à tester grâce aux `overrides`. Provider est plus limité pour un projet de cette taille. |
| Modèles JSON Flutter | Fabriques `fromJson` typées écrites à la main, couvertes par des tests | `json_serializable` écarté à l'implémentation : pas d'étape `build_runner`, code lisible pendant la soutenance, désérialisation testée (`test/core/api_client_test.dart`) |
| Composants Material | `material_ui` (Flutter 3.50 sort Material du SDK) + `MaterialUiCompatibilityBridge` + `LegacyMaterialSurface` | Les paquets tiers (fl_chart, table_calendar, printing) utilisent encore `package:flutter/material.dart` : le pont leur transmet thème et traductions, et `LegacyMaterialSurface` leur fournit la surface `Material` de l'ancienne bibliothèque (sinon « No Material widget found » sur le calendrier et l'aperçu PDF) |
| Navigation | `go_router` avec `redirect` basé sur l'état d'authentification et le rôle | Routes protégées côté client (confort), `ShellRoute` pour la barre de navigation propre à chaque rôle |
| Génération PDF | **Côté Flutter** (`pdf` + `printing`) à partir des données renvoyées par l'API | Conforme à la stack demandée. L'autorisation reste contrôlée par le backend, qui ne renvoie les données d'une ordonnance ou d'une facture qu'à un utilisateur autorisé. |
| Refresh token | Jeton **opaque** aléatoire (256 bits), stocké **haché SHA-256** en base, rotation à chaque usage, détection de réutilisation par « famille » | Un vol de la base ne livre pas de tokens utilisables. La réutilisation d'un token déjà consommé révoque toute la famille (vol présumé). |
| Access token | JWT HS256, 15 min, claims `sub` (id), `role`, `email` | Sans état côté serveur. Le secret (≥ 256 bits) vient d'une variable d'environnement. |
| Concurrence RDV | Verrou pessimiste JPA (`@Lock(PESSIMISTIC_WRITE)`) sur `doctors` puis `patients` | Voir l'analyse fonctionnelle, §4.1 |
| Numérotation documents | Table `document_sequences` verrouillée en `FOR UPDATE` | Numéros uniques, sans trou, même sous concurrence |
| Migrations | Flyway : `db/migration` (schéma uniquement). Aucune donnée insérée hormis la ligne de paramètres du cabinet ; le compte ADMIN initial est créé par `BootstrapAdminInitializer` depuis `.env` | La base réelle ne contient que des données saisies par le cabinet. Les tests (JUnit, script de fumée en profil `smoke`) utilisent une base séparée `medicabinet_test`, vidée à chaque exécution |
| Mapping DTO | DTO en `record` Java avec une méthode `from(entité)` | Mapping explicite et lisible, sans processeur d'annotations supplémentaire (MapStruct écarté à l'implémentation). Aucune entité JPA dans les réponses. |
| Base de données | **MariaDB 10.6 (XAMPP)**, SQL compatible MySQL 8.0.16+ | Choix de l'utilisateur : réutiliser XAMPP. Le schéma n'utilise que des fonctions communes aux deux SGBD (CHECK, InnoDB, DATETIME(6)), donc la migration vers MySQL 8 se limite à changer `DB_URL`. |
| Erreurs API | Format unique `ApiError` (RFC 7807 simplifiée) via `@RestControllerAdvice` | Le client Flutter traite toutes les erreurs de la même façon |
| Versions | Spring Boot stable compatible Java 21, versions exactes vérifiées sur Maven Central / pub.dev **au début des phases 2 et 3** | Éviter des versions inventées ou incompatibles |

## 3. Architecture backend

### 3.1 Arborescence (package `com.medicabinet`)

```
backend/
├── pom.xml
├── mvnw, mvnw.cmd, .mvn/            # Maven Wrapper : pas besoin d'installer Maven
├── .env.example                     # modèle des variables d'environnement (sans secret)
└── src/
    ├── main/java/com/medicabinet/
    │   ├── MediCabinetApplication.java
    │   ├── config/          # OpenApiConfig, JpaAuditingConfig, CorsConfig, SchedulingConfig, AppProperties
    │   ├── security/        # SecurityConfig, JwtService, JwtAuthenticationFilter,
    │   │                    # CurrentUser, AccessGuard (contrôles d'accès métier), RestAuthEntryPoint
    │   ├── common/          # BaseEntity (createdAt/updatedAt), PageResponse<T>, DocumentNumberService, Money utils
    │   ├── exception/       # GlobalExceptionHandler, ApiError, NotFoundException,
    │   │                    # BusinessRuleException, ConflictException, ForbiddenException
    │   ├── audit/           # AuditLog, AuditLogRepository, AuditService, AuditController (ADMIN)
    │   ├── auth/            # controller / service / dto, RefreshToken, PasswordResetToken
    │   ├── user/            # User, Role (enum), UserRepository, UserService, UserController (ADMIN)
    │   ├── settings/        # ClinicSettings (paramètres cabinet)
    │   ├── doctor/          # Doctor, DoctorSchedule, DoctorUnavailability, DoctorService, AvailabilityService
    │   ├── patient/         # Patient, MedicalRecord, PatientService, PatientSpecifications (filtres)
    │   ├── appointment/     # Appointment, AppointmentStatus, AppointmentService (règles RDV-1..9)
    │   ├── consultation/    # Consultation, ConsultationService
    │   ├── prescription/    # Prescription, PrescriptionItem, PrescriptionService
    │   ├── invoice/         # Invoice, InvoiceStatus, InvoiceService
    │   ├── payment/         # Payment, PaymentMethod, PaymentService
    │   ├── notification/    # Notification, NotificationService, ReminderScheduler, FcmGateway (optionnel)
    │   └── dashboard/       # DashboardService (requêtes d'agrégation), DashboardController
    ├── main/resources/
    │   ├── application.yml          # valeurs par défaut, références ${ENV_VAR}
    │   ├── application-dev.yml      # profil dev (logs détaillés)
    │   ├── application-prod.yml
    │   ├── application-smoke.yml    # base de test pour scripts/smoke-test.mjs
    │   └── db/migration/V1__create_users_and_auth.sql … V8__…
    └── test/java/com/medicabinet/   # tests unitaires, @WebMvcTest, @SpringBootTest
```

Chaque module métier suit la même structure interne :

```
appointment/
├── Appointment.java              # entité JPA
├── AppointmentStatus.java        # enum
├── AppointmentRepository.java    # Spring Data JPA (+ requêtes de chevauchement)
├── AppointmentService.java       # règles métier, @Transactional
├── AppointmentController.java    # REST, validation @Valid, @PreAuthorize
├── AppointmentMapper.java        # MapStruct entité <-> DTO
└── dto/
    ├── AppointmentCreateRequest.java
    ├── AppointmentUpdateRequest.java
    └── AppointmentResponse.java
```

### 3.2 Sécurité : deux niveaux de contrôle

1. **Par rôle** : `@PreAuthorize("hasAnyRole('ADMIN','SECRETARY')")` sur les endpoints.
2. **Par propriété de la donnée** : `AccessGuard` dans les services. Exemples :
   `assertDoctorCanAccessPatient(doctorId, patientId)`, `assertPatientOwns(appointment)`.
   Cela empêche un patient d'accéder à `/api/appointments/42` s'il ne s'agit pas de son
   rendez-vous (protection contre l'IDOR, *Insecure Direct Object Reference*).

Les accès refusés renvoient `403`, les ressources d'un autre patient renvoient `404`
(on ne révèle pas leur existence), et un token invalide ou expiré renvoie `401`.

### 3.3 Configuration et secrets

```yaml
# application.yml (extrait — aucun secret en clair)
spring:
  datasource:
    url: ${DB_URL:jdbc:mysql://localhost:3306/medicabinet?serverTimezone=Africa/Casablanca}
    username: ${DB_USERNAME}
    password: ${DB_PASSWORD}
  jpa:
    open-in-view: false
    hibernate.ddl-auto: validate     # le schéma est géré par Flyway uniquement
app:
  jwt:
    secret: ${JWT_SECRET}            # obligatoire, >= 32 octets en Base64
    access-token-ttl: PT15M
    refresh-token-ttl: P7D
  bootstrap-admin:
    email: ${ADMIN_EMAIL:}
    password: ${ADMIN_PASSWORD:}
  fcm:
    enabled: false
```

Le fichier `.gitignore` exclut `.env`, `application-local.yml` et les clés Firebase.
Un fichier `.env.example` documente chaque variable.

## 4. Catalogue des endpoints REST (préfixe `/api`)

| Module | Méthode et chemin | Rôles |
|---|---|---|
| **Auth** | `POST /auth/register` · `POST /auth/login` · `POST /auth/refresh` · `POST /auth/logout` · `GET /auth/me` · `PUT /auth/me` · `PUT /auth/me/password` · `POST /auth/forgot-password` · `POST /auth/reset-password` | public / authentifié |
| **Users** | `GET /users?role=&enabled=&q=&page=` · `POST /users` · `GET/PUT/DELETE /users/{id}` · `PATCH /users/{id}/status` | ADMIN |
| **Doctors** | `GET /doctors?specialty=&q=` · `GET /doctors/{id}` | tous |
| | `POST /doctors` · `PUT /doctors/{id}` | ADMIN |
| | `GET/PUT /doctors/{id}/schedules` · `GET/POST/DELETE /doctors/{id}/unavailabilities` | ADMIN, le DOCTOR lui-même |
| | `GET /doctors/{id}/availability?date=` (créneaux libres) | tous |
| **Patients** | `GET /patients?q=&gender=&archived=&page=` · `POST /patients` · `GET/PUT /patients/{id}` · `PATCH /patients/{id}/archive` · `POST /patients/{id}/account` | ADMIN, SECRETARY (DOCTOR : lecture de ses patients) |
| | `GET /patients/{id}/appointments` · `/consultations` · `/prescriptions` · `/invoices` | selon la matrice |
| | `GET/PUT /patients/{id}/medical-record` | DOCTOR autorisé (PATIENT : lecture partielle) |
| **Appointments** | `GET /appointments?doctorId=&patientId=&from=&to=&status=&page=` · `POST /appointments` · `GET/PUT /appointments/{id}` · `PATCH /appointments/{id}/status` | selon la matrice |
| **Consultations** | `POST /consultations` · `GET/PUT /consultations/{id}` · `PATCH /consultations/{id}/complete` | DOCTOR (PATIENT : lecture filtrée) |
| **Prescriptions** | `POST /prescriptions` · `GET/PUT /prescriptions/{id}` · `PATCH /prescriptions/{id}/issue` · `PATCH /prescriptions/{id}/cancel` | DOCTOR (PATIENT : lecture) |
| **Invoices** | `GET /invoices?status=&patientId=&from=&to=&page=` · `POST /invoices` · `GET/PUT /invoices/{id}` | ADMIN, SECRETARY (lecture DOCTOR / PATIENT) |
| **Payments** | `POST /invoices/{id}/payments` · `GET /invoices/{id}/payments` | ADMIN, SECRETARY |
| **Notifications** | `GET /notifications?unread=&page=` · `GET /notifications/unread-count` · `PATCH /notifications/{id}/read` · `PATCH /notifications/read-all` · `POST /notifications/device-token` | authentifié (ses propres notifications) |
| **Dashboard** | `GET /dashboard/admin` · `/doctor` · `/secretary` · `/patient` · `GET /dashboard/admin/monthly?year=` | rôle correspondant |
| **Settings** | `GET /settings` (public : nom, coordonnées) · `PUT /settings` | ADMIN |
| **Audit** | `GET /audit-logs?entityType=&actorId=&from=&to=&page=` | ADMIN |

Format d'erreur unique :

```json
{
  "timestamp": "2026-11-27T10:15:30",
  "status": 409,
  "error": "APPOINTMENT_CONFLICT",
  "message": "Le médecin a déjà un rendez-vous sur ce créneau.",
  "path": "/api/appointments",
  "fieldErrors": []
}
```

Format de page unique : `{ "content": [...], "page": 0, "size": 20, "totalElements": 134, "totalPages": 7 }`.

## 5. Architecture Flutter

### 5.1 Arborescence (organisée par fonctionnalité)

```
mobile/
├── pubspec.yaml
├── android/app/src/main/res/xml/network_security_config.xml   # HTTP autorisé en dev uniquement
└── lib/
    ├── main.dart
    ├── app.dart                         # MaterialApp.router + thème
    ├── core/
    │   ├── config/env.dart              # API_BASE_URL via --dart-define
    │   ├── network/
    │   │   ├── api_client.dart          # instance Dio, timeouts
    │   │   ├── auth_interceptor.dart    # ajoute le Bearer, refresh sur 401 (file d'attente)
    │   │   ├── api_exception.dart       # mapping DioException -> erreurs métier lisibles
    │   │   └── paged.dart               # PageResponse<T>
    │   ├── storage/token_storage.dart   # flutter_secure_storage
    │   ├── router/app_router.dart       # GoRouter + redirect par rôle
    │   ├── theme/                       # app_colors.dart, app_theme.dart, typography
    │   ├── widgets/                     # AppButton, AppTextField, StatCard, StatusChip, EmptyState,
    │   │                                # ErrorView, LoadingView, ConfirmDialog, AsyncValueView, PagedListView
    │   └── utils/                       # formatters (dates, MAD), validators
    └── features/
        ├── auth/            # splash, onboarding, login, register, forgot password
        ├── dashboard/       # admin_dashboard, doctor_dashboard, secretary_dashboard, patient_dashboard
        ├── users/           # gestion des comptes (ADMIN)
        ├── patients/        # liste, détails, formulaire
        ├── doctors/         # liste, détails, horaires
        ├── appointments/    # calendrier, création, détails
        ├── consultations/   # écran de consultation, dossier médical
        ├── prescriptions/   # rédaction, liste, PDF
        ├── invoices/        # liste, détails, paiement, PDF
        ├── notifications/
        ├── profile/
        └── settings/
```

Chaque fonctionnalité contient trois dossiers :

```
features/appointments/
├── data/           # appointment_model.dart (+ .g.dart), appointment_repository.dart (appels API)
├── application/    # providers et contrôleurs Riverpod (AsyncNotifier) : la logique, sans widget
└── presentation/   # écrans et widgets : affichage seulement
```

La logique métier ne se trouve jamais dans les widgets. Les règles d'autorité restent sur le
serveur. Flutter fait uniquement de la validation de formulaire pour le confort.

### 5.2 Navigation par rôle (Bottom Navigation Bar)

| Rôle | Onglets |
|---|---|
| ADMIN | Accueil · Comptes · Médecins · Patients · Plus (RDV, factures, paramètres, audit) |
| DOCTOR | Accueil · Planning · Patients · Notifications · Profil |
| SECRETARY | Accueil · Rendez-vous · Patients · Factures · Profil |
| PATIENT | Accueil · Rendez-vous · Dossier · Factures · Profil |

### 5.3 Configuration de l'URL de l'API

| Environnement | `API_BASE_URL` | Commande |
|---|---|---|
| **Navigateur Google Chrome** | `http://localhost:8080/api` (valeur par défaut sur le web) | `flutter run -d chrome --web-port 5000` (port 5000 = origine autorisée par `CORS_ALLOWED_ORIGINS`) |
| Émulateur Android standard | `http://10.0.2.2:8080/api` (valeur par défaut sur mobile) | `flutter run` |
| Simulateur iOS | `http://localhost:8080/api` | `flutter run --dart-define=API_BASE_URL=http://localhost:8080/api` |
| Téléphone physique (même Wi-Fi) | `http://<IP_LAN_DU_PC>:8080/api` (ex. 192.168.1.20) | `flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8080/api` |
| Production | `https://api.<domaine>/api` (HTTPS obligatoire) | `flutter build apk --dart-define=API_BASE_URL=https://…` |

Sur un téléphone physique, `localhost` désigne le téléphone lui-même, pas le PC.
Le PC doit autoriser le port 8080 dans le pare-feu Windows (procédure documentée en phase 4).

### 5.4 Flux de rafraîchissement du token (intercepteur Dio)

1. Une requête reçoit `401 TOKEN_EXPIRED`.
2. L'intercepteur met les requêtes suivantes en attente et appelle `POST /auth/refresh` **une seule fois**.
3. En cas de succès, il enregistre les nouveaux tokens et rejoue les requêtes en attente.
4. En cas d'échec (token révoqué ou expiré), il efface le stockage sécurisé et redirige vers Login
   avec le message « Session expirée ».

## 6. Prérequis du poste de développement (état constaté)

Vérification initiale du 27/11/2026 (avant installation). État au 16/12/2026 : JDK 21, Flutter 3.50.1,
SDK Android en ligne de commande et XAMPP (MariaDB 10.6) installés ; le développement se fait dans VS Code,
avec Google Chrome comme cible principale (voir mobile/README.md).

| Outil | Requis | État constaté |
|---|---|---|
| JDK | 21 (Temurin recommandé) | ❌ seul **Java 8** est installé (`C:\jdk-8u503…`) : à installer |
| Maven | via Maven Wrapper (`mvnw`) | ✅ pas d'installation nécessaire |
| MySQL | 8.x + Workbench | ❌ non détecté |
| Flutter SDK | stable récent | ❌ non détecté |
| Android Studio + SDK + émulateur | — | ❌ non détecté |
| IntelliJ IDEA, VS Code, Postman | — | à vérifier |
| Git | — | ✅ installé |

Remarque : le build iOS nécessite macOS et Xcode. Sous Windows, on développe et on teste sur Android.
Le code reste compatible iOS.
