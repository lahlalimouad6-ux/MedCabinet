# MediCabinet — Phase 1.1 : Analyse fonctionnelle

> Document de conception — version 1.0 (Phase 1)
> Projet académique 5ème année Génie Informatique (EMSI)

## 1. Contexte et objectif

MediCabinet est une application (web Google Chrome, Android, iOS) de gestion d'un cabinet médical.
Elle centralise les comptes, les patients, les médecins, les rendez-vous, les consultations,
les dossiers médicaux, les ordonnances, la facturation, les notifications et les statistiques.

Quatre espaces distincts sont proposés selon le rôle connecté : **ADMIN**, **DOCTOR**,
**SECRETARY**, **PATIENT**. Toutes les règles d'accès sont appliquées **par le backend**.
L'interface Flutter se contente d'adapter l'affichage.

## 2. Acteurs

| Acteur | Description | Création du compte |
|---|---|---|
| ADMIN | Gère le cabinet, les comptes et les paramètres | Compte initial créé au premier démarrage (variables d'environnement) |
| DOCTOR | Réalise les consultations, rédige les ordonnances | Créé par l'ADMIN |
| SECRETARY | Accueil, rendez-vous, facturation | Créé par l'ADMIN |
| PATIENT | Consulte ses données, demande des rendez-vous | Auto-inscription, ou accès créé par la secrétaire |
| Système (planificateur) | Envoie les rappels, purge les tokens expirés | — |

## 3. Matrice des permissions (appliquée côté serveur)

Légende : ✅ autorisé · 🔸 restreint (voir note) · ❌ interdit

| Ressource / action | ADMIN | DOCTOR | SECRETARY | PATIENT |
|---|---|---|---|---|
| Gérer les comptes (CRUD, activer/désactiver) | ✅ | ❌ | ❌ | ❌ |
| Gérer les médecins et leurs horaires | ✅ | 🔸 ses propres horaires | ❌ (lecture) | ❌ (lecture publique) |
| Paramètres du cabinet | ✅ | ❌ | ❌ | ❌ |
| Fiche administrative patient (lecture) | ✅ | 🔸 ses patients | ✅ | 🔸 la sienne |
| Fiche administrative patient (création / modif.) | ✅ | ❌ | ✅ | 🔸 son profil |
| Archiver un patient | ✅ | ❌ | ✅ | ❌ |
| Rendez-vous : créer | ✅ | ❌ | ✅ (CONFIRMED direct) | 🔸 demande (PENDING) |
| Rendez-vous : confirmer / modifier | ✅ | 🔸 les siens | ✅ | ❌ |
| Rendez-vous : annuler | ✅ | 🔸 les siens | ✅ | 🔸 les siens, délai minimal |
| Rendez-vous : marquer COMPLETED / NO_SHOW | ❌ | 🔸 les siens | ✅ | ❌ |
| Dossier médical / consultations (lecture) | ❌ (1) | 🔸 patients suivis (2) | ❌ (1) | 🔸 partie autorisée (3) |
| Consultation : créer / modifier | ❌ | 🔸 les siennes (4) | ❌ | ❌ |
| Ordonnance : créer / modifier | ❌ | 🔸 les siennes | ❌ | ❌ |
| Ordonnance : lire / PDF | ❌ | 🔸 patients suivis | ❌ | 🔸 les siennes |
| Factures : créer / modifier / paiements | ✅ | ❌ | ✅ | ❌ |
| Factures : lecture | ✅ | 🔸 les siennes | ✅ | 🔸 les siennes |
| Statistiques globales | ✅ | 🔸 personnelles | 🔸 accueil | 🔸 personnelles |
| Journal d'audit | ✅ (lecture) | ❌ | ❌ | ❌ |

**Notes — décisions de confidentialité :**

1. **L'ADMIN et la SECRETARY n'accèdent pas au contenu médical** (symptômes, diagnostic,
   notes). Ils voient uniquement les données administratives et financières. C'est le principe
   du *besoin d'en connaître*, cohérent avec la loi marocaine 09-08 sur la protection des
   données personnelles (les données de santé sont des données sensibles).
2. Un médecin accède au dossier d'un patient **seulement s'il existe au moins un rendez-vous
   ou une consultation entre eux**. Ce lien est vérifié par une requête à chaque accès.
3. Le patient voit ses consultations (motif, diagnostic, traitement recommandé) et ses ordonnances,
   **mais pas les `notes médicales` privées** du médecin.
4. Une consultation `COMPLETED` n'est plus modifiable librement. Toute modification ultérieure
   est un *amendement* tracé dans `audit_logs`.

## 4. Règles métier

### 4.1 Rendez-vous

| # | Règle | Mise en œuvre |
|---|---|---|
| RDV-1 | Un médecin ne peut pas avoir deux RDV qui se chevauchent | Requête de chevauchement `start < :end AND end > :start` sur les statuts actifs (PENDING, CONFIRMED) |
| RDV-2 | Un patient ne peut pas avoir deux RDV simultanés | Même contrôle côté patient |
| RDV-3 | Le RDV respecte les horaires du médecin | Le créneau doit être entièrement inclus dans une plage `doctor_schedules` du jour, et hors `doctor_unavailabilities` |
| RDV-4 | Pas de RDV dans le passé | `start > now()` (fuseau `Africa/Casablanca`) |
| RDV-5 | Contrôles côté backend | Service `AppointmentService` transactionnel. Flutter ne fait qu'afficher les créneaux libres |
| RDV-6 | Protection contre la concurrence | Verrou pessimiste `SELECT … FOR UPDATE` sur la ligne du médecin, **puis** sur celle du patient (ordre fixe pour éviter les interblocages), dans la même transaction que le contrôle et l'insertion |
| RDV-7 | Durée du créneau | Par défaut, la durée de consultation du médecin (`consultation_duration_min`) |
| RDV-8 | Annulation par le patient | Autorisée jusqu'à `X` heures avant (paramètre cabinet, 24 h par défaut) |
| RDV-9 | Transitions de statut | voir le diagramme d'états ci-dessous |

```mermaid
stateDiagram-v2
    [*] --> PENDING : demande patient
    [*] --> CONFIRMED : créé par secrétaire/admin
    PENDING --> CONFIRMED : confirmation
    PENDING --> CANCELLED : annulation / refus
    CONFIRMED --> CANCELLED : annulation
    CONFIRMED --> COMPLETED : consultation terminée
    CONFIRMED --> NO_SHOW : patient absent
    CANCELLED --> [*]
    COMPLETED --> [*]
    NO_SHOW --> [*]
```

> **Pourquoi un verrou sur la ligne `doctors` plutôt qu'une contrainte unique ?**
> MySQL ne propose pas de contrainte d'exclusion sur des intervalles (contrairement à PostgreSQL).
> Une contrainte `UNIQUE(doctor_id, start)` n'empêche pas deux créneaux qui se chevauchent
> (ex. 10:00–10:30 et 10:15–10:45). Verrouiller la ligne du médecin sérialise les réservations
> **d'un même médecin** sans bloquer celles des autres. C'est simple, sûr et démontrable par un test
> concurrent.

### 4.2 Consultations et dossier médical

- Une consultation est liée à un patient et à un médecin, et facultativement à un rendez-vous
  (une urgence sans RDV est possible). **Un rendez-vous a au plus une consultation.**
- Statuts : `IN_PROGRESS` → `COMPLETED`. Le passage à `COMPLETED` fait passer le RDV associé à `COMPLETED`.
- Chaque patient a **un** dossier médical (`medical_records`) : antécédents, allergies,
  maladies chroniques, traitements au long cours. Il est créé automatiquement avec le patient.
- Toute lecture ou modification de données médicales par un médecin est journalisée (`audit_logs`).

### 4.3 Ordonnances

- Numérotation unique et séquentielle par année : `ORD-2026-000001`.
- Une ordonnance contient **1 à n** médicaments (dosage, fréquence, durée, instructions).
- Modifiable par son auteur tant qu'elle n'est pas `ISSUED`. Une fois émise, elle peut seulement être
  annulée (`CANCELLED`) et remplacée. On ne réécrit pas un document déjà remis au patient.
- Le PDF porte la mention : *« Document généré par MediCabinet. Sa validité juridique nécessite
  la conformité aux exigences réglementaires applicables. »*

### 4.4 Facturation et paiements

- Devise unique : **MAD** (affichage « DH »). Montants en `DECIMAL(10,2)`, jamais en `double`.
- Numérotation : `FAC-2026-000001`.
- `reste à payer = montant total − somme des paiements` (calculé dans le service, jamais saisi).
- Statut calculé : `UNPAID` (payé = 0), `PARTIALLY_PAID` (0 < payé < total), `PAID` (payé = total).
- Un paiement ne peut pas dépasser le reste à payer. Un paiement doit être strictement positif.
- Le montant d'une facture n'est modifiable que si aucun paiement n'est enregistré.
- Paiement par carte : on enregistre seulement le moyen et une référence libre facultative
  (n° de ticket TPE). **Aucune donnée de carte n'est stockée.**
- L'enregistrement d'un paiement verrouille la ligne de la facture (`FOR UPDATE`), ce qui évite
  un double encaissement concurrent.

### 4.5 Comptes et authentification

- Mot de passe : 8 caractères minimum, au moins une lettre et un chiffre. Haché avec BCrypt (coût 12).
- Un compte désactivé ne peut plus se connecter, et ses refresh tokens sont révoqués immédiatement.
- **Pas de liaison automatique par email** entre une auto-inscription et un dossier patient
  déjà créé par la secrétaire. Sans vérification de l'email, quelqu'un pourrait s'inscrire avec
  l'adresse d'un autre et lire son dossier. La liaison passe par la secrétaire
  (« créer l'accès patient » sur un dossier existant).
- Mot de passe oublié : génération d'un jeton à usage unique valable 30 min, stocké haché.
  Le lien et le jeton sont envoyés par email dès qu'un serveur SMTP est configuré (`SMTP_*` dans
  `backend/.env`, envoi après validation de la transaction, échec SMTP jamais révélé au client).
  **Sans SMTP, le lien est seulement écrit dans les logs du backend en profil `dev`**, et l'administrateur
  peut définir un nouveau mot de passe depuis la gestion des comptes.

### 4.6 Notifications

- Notifications internes stockées en base : confirmation, annulation, rappel (la veille, via une tâche
  planifiée `@Scheduled`), nouvelle ordonnance, facture disponible.
- Firebase Cloud Messaging : **intégration optionnelle, désactivée par défaut**
  (`app.fcm.enabled=false`). La procédure de configuration sera documentée. Elle ne sera pas
  déclarée fonctionnelle sans projet Firebase configuré.

## 5. Cas d'utilisation par rôle (synthèse)

Le diagramme détaillé est dans [04-diagrammes-uml.md](04-diagrammes-uml.md).

| Module | Cas d'utilisation |
|---|---|
| Authentification | S'inscrire (patient), se connecter, se déconnecter, renouveler la session, mot de passe oublié, consulter son profil |
| Comptes (ADMIN) | Lister / créer / modifier / désactiver / supprimer un compte (suppression seulement si aucune donnée liée, sinon désactivation) |
| Médecins | Créer, modifier, définir horaires hebdomadaires, déclarer indisponibilités, consulter planning et statistiques |
| Patients | Créer, modifier, rechercher (nom, téléphone, email), filtrer (sexe, archivé), archiver, créer l'accès patient |
| Rendez-vous | Consulter créneaux libres, demander, créer, modifier, confirmer, annuler, clôturer, filtrer par médecin / date / statut, vue calendrier |
| Consultations | Démarrer depuis un RDV, saisir symptômes / diagnostic / observations / traitement / notes, clôturer, amender, consulter l'historique |
| Dossier médical | Consulter et mettre à jour antécédents / allergies |
| Ordonnances | Rédiger avec plusieurs médicaments, émettre, annuler, consulter, générer / télécharger le PDF |
| Facturation | Créer une facture (depuis une consultation), enregistrer un paiement, historique, impayés, PDF |
| Notifications | Lister, marquer comme lue, tout marquer comme lu, compteur non lus |
| Tableaux de bord | Indicateurs et graphiques mensuels par rôle |
| Paramètres | Nom / adresse / téléphone du cabinet, délai d'annulation patient, tarif par défaut de consultation |

## 6. Exigences non fonctionnelles

| Domaine | Exigence |
|---|---|
| Sécurité | JWT d'accès court (15 min), refresh token opaque avec rotation et détection de réutilisation, BCrypt, CORS restreint, secrets en variables d'environnement, aucune entité JPA exposée |
| Confidentialité | Cloisonnement médical, journal d'audit, aucune donnée de démonstration en base réelle ; les tests utilisent une base séparée |
| Intégrité | Clés étrangères en `RESTRICT` (pas de cascade destructrice sur les données médicales), archivage logique |
| Performance | Pagination serveur sur toutes les listes, index sur les colonnes de recherche et de filtrage |
| Fuseau horaire | Stockage en `DATETIME` en heure locale du cabinet (`Africa/Casablanca`), la JVM étant forcée sur ce fuseau |
| Ergonomie | Material 3, bleu médical #1976D2, accent #16A34A, fond #F5F7FA, états de chargement, d'erreur et vides partout |
| Qualité | Tests unitaires, tests de contrôleurs et de sécurité (backend), tests de widgets et de services (Flutter), ouverture automatique de chaque écran pour chaque rôle |
| Portabilité | Web (Google Chrome), Android et iOS, URL d'API configurable (navigateur, émulateur, téléphone physique, production) |
