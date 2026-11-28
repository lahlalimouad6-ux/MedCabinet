# MediCabinet — Backend (Spring Boot)

API REST de gestion de cabinet médical : authentification JWT, 4 rôles, patients, médecins,
rendez-vous, consultations, ordonnances, facturation (MAD), notifications et statistiques.

| Élément | Version |
|---|---|
| Java | 21 (testé avec Oracle JDK 21.0.12) |
| Spring Boot | 4.2.0 (Spring Security 7, Hibernate 7) |
| Base de données | MariaDB 10.6 (XAMPP), SQL compatible MySQL 8.0.16+ |
| Migrations | Flyway (module `flyway-mysql`, qui couvre aussi MariaDB) |
| JWT | jjwt 0.13.0 |
| Documentation | springdoc-openapi 3.2.1 (Swagger UI) |
| Build | Maven Wrapper (`mvnw`) : aucune installation de Maven nécessaire |

## 1. Prérequis

- **JDK 21**, avec `JAVA_HOME` pointant dessus. Vérification : `java -version` doit afficher 21.
- **XAMPP** avec le service **MySQL** (MariaDB) démarré depuis le XAMPP Control Panel.
- Node.js (facultatif), uniquement pour le script de tests de fumée.

## 2. Configurer la base de données

Dans phpMyAdmin (`http://localhost/phpmyadmin`, onglet SQL) ou en ligne de commande
(`C:\Users\HP\Desktop\xampp\mysql\bin\mysql.exe -u root`), exécuter :

```sql
CREATE DATABASE medicabinet      CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE DATABASE medicabinet_test CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER 'medicabinet'@'localhost' IDENTIFIED BY 'choisir-un-mot-de-passe';
CREATE USER 'medicabinet'@'127.0.0.1' IDENTIFIED BY 'choisir-un-mot-de-passe';
GRANT ALL PRIVILEGES ON medicabinet.*      TO 'medicabinet'@'localhost', 'medicabinet'@'127.0.0.1';
GRANT ALL PRIVILEGES ON medicabinet_test.* TO 'medicabinet'@'localhost', 'medicabinet'@'127.0.0.1';
FLUSH PRIVILEGES;
```

Il ne faut **pas** créer les tables à la main : Flyway les crée au premier démarrage
(`src/main/resources/db/migration/V1..V8`).

> La base `medicabinet_test` est **vidée et recréée** à chaque exécution des tests.
> Ne jamais y mettre de données à conserver.

## 3. Configurer le backend

Copier `.env.example` en `.env`, dans ce dossier `backend/`, puis renseigner les valeurs :

```properties
DB_URL=jdbc:mariadb://localhost:3306/medicabinet
DB_USERNAME=medicabinet
DB_PASSWORD=le-mot-de-passe-choisi
TEST_DB_URL=jdbc:mariadb://localhost:3306/medicabinet_test
JWT_SECRET=<48 octets aléatoires en Base64>
ADMIN_EMAIL=admin@medicabinet.ma
ADMIN_PASSWORD=<mot de passe de l'administrateur initial>
```

- Pour générer `JWT_SECRET` dans Git Bash : `head -c 48 /dev/urandom | base64`.
- Le fichier `.env` est lu automatiquement (`spring.config.import`) et **exclu de Git**.
- Le compte ADMIN est créé au premier démarrage s'il n'existe pas.

| Profil | Activation | Effet |
|---|---|---|
| `dev` (par défaut) | — | Données de démonstration fictives, lien « mot de passe oublié » affiché dans la console |
| `prod` | `--spring.profiles.active=prod` | Aucune donnée de démonstration, Swagger désactivé |
| `test` | automatique dans les tests | Base `medicabinet_test` recréée |

## 4. Lancer le backend

**Méthode recommandée sous Windows** : le script force Java 21 et le réglage Avast pour sa
fenêtre uniquement. Il fonctionne même si `JAVA_HOME` pointe encore sur un autre JDK.

```powershell
.\start-backend.cmd
```

Méthode classique, depuis le dossier `backend/` (suppose que `java -version` affiche 21) :

```bash
# Git Bash
./mvnw spring-boot:run
```
```powershell
# PowerShell / CMD
.\mvnw.cmd spring-boot:run
```

> **Erreur `class file version 61.0 ... only recognizes class file versions up to 52.0`** :
> Maven tourne avec Java 8. Un terminal hérite des variables d'environnement de VS Code au
> moment où VS Code a été lancé : fermez **complètement** VS Code puis rouvrez-le après avoir
> changé `JAVA_HOME`. Vous pouvez aussi utiliser `start-backend.cmd`.
>
> Les avertissements `Could not transfer metadata ... HTTP Status: 401` (flyway-community-db-support,
> MavenFeed) sont sans effet : ce sont des dépôts optionnels déclarés par Flyway.
>
> **Erreur `Port 8080 was already in use`** : un autre backend tourne déjà. Fermez-le, ou
> trouvez le processus avec `netstat -ano | findstr :8080` puis arrêtez-le avec `taskkill /PID <pid> /F`.

Le serveur démarre sur **http://localhost:8080**. Le message attendu est
`Started MediCabinetApplication`. Au premier lancement, la console doit aussi afficher :

```
Successfully applied 8 migrations to schema `medicabinet`
Compte administrateur initial créé : admin@medicabinet.ma
Données de démonstration insérées : 3 médecins, 12 patients.
```

Pour ouvrir le projet dans IntelliJ IDEA : *File > Open > dossier `backend`*, choisir le JDK 21,
puis lancer `MediCabinetApplication`. Le fichier `.env` est lu car le répertoire de travail est `backend/`.

### ⚠️ Antivirus Avast : erreur « PKIX path building failed »

Avast inspecte les connexions HTTPS et remplace les certificats par le sien. Java ne le
reconnaît pas, et Maven ne peut alors plus télécharger les dépendances. Deux solutions :

1. **Recommandé :** faire utiliser à Java le magasin de certificats Windows, qui contient la racine Avast :
   ```powershell
   [Environment]::SetEnvironmentVariable('MAVEN_OPTS','-Djavax.net.ssl.trustStoreType=Windows-ROOT','User')
   ```
   Redémarrer ensuite VS Code ou le terminal.
2. Ou, dans Avast : *Menu > Paramètres > Protection > Agent Web > désactiver « Activer l'analyse HTTPS »*.

Le même problème peut toucher Gradle lors du build Flutter Android, qui se règle de la même façon.

## 5. Tester

### Documentation interactive (Swagger)

- Swagger UI : **http://localhost:8080/swagger-ui.html**
- Spécification OpenAPI : http://localhost:8080/v3/api-docs
- Bouton **Authorize** : coller l'`accessToken` renvoyé par `POST /api/auth/login`.

### Postman

Importer `docs/postman/MediCabinet.postman_collection.json`. Lancer d'abord une requête
« Connexion … » : le token est enregistré dans la collection et réutilisé par toutes les requêtes.

### Tests automatisés (JUnit 5)

```bash
./mvnw test
```

| Classe | Type | Ce qui est vérifié |
|---|---|---|
| `AppointmentRulesTest` | unitaire (Mockito) | RDV-1 à RDV-4 : passé, horaires, indisponibilités, chevauchements médecin et patient |
| `AppointmentStatusTest` | unitaire | Transitions de statut autorisées et interdites |
| `InvoiceTest` | unitaire | Paiement partiel, reste à payer, dépassement, montant figé après paiement |
| `JwtServiceTest` | unitaire | Token valide, expiré, falsifié ; secret obligatoire |
| `AuthIntegrationTest` | intégration | Connexion invalide, inscription, token expiré, rotation et réutilisation du refresh token, déconnexion, compte désactivé |
| `PermissionIntegrationTest` | intégration | 401 et 403 par rôle, confidentialité médicale, accès d'un patient aux données d'un autre (IDOR), médecin limité à ses patients |
| `AppointmentIntegrationTest` | intégration | Conflits 409, créneau libéré, annulation tardive, **8 réservations simultanées : une seule réussit** |
| `BillingIntegrationTest` | intégration | Facture partiellement payée de bout en bout, isolement entre patients |

Les tests d'intégration nécessitent que MariaDB soit démarré.

### Tests de fumée de bout en bout (serveur lancé)

```bash
node scripts/smoke-test.mjs            # 76 vérifications HTTP sur les données de démo
```

## 6. Identifiants de démonstration (profil `dev`, données fictives)

| Rôle | Email | Mot de passe |
|---|---|---|
| ADMIN | `admin@medicabinet.ma` | valeur de `ADMIN_PASSWORD` dans `.env` |
| SECRETARY | `secretaire@demo.medicabinet.ma` | `Demo@2026` |
| DOCTOR (Médecine générale) | `dr.alaoui@demo.medicabinet.ma` | `Demo@2026` |
| DOCTOR (Cardiologie) | `dr.bennani@demo.medicabinet.ma` | `Demo@2026` |
| DOCTOR (Pédiatrie) | `dr.chraibi@demo.medicabinet.ma` | `Demo@2026` |
| PATIENT | `patient@demo.medicabinet.ma` | `Demo@2026` |

Toutes les personnes, adresses et données médicales de démonstration sont **inventées** et
signalées par la mention « démo ». Le jeu contient environ 4 mois d'historique : rendez-vous,
consultations, ordonnances, factures et paiements, plus 2 semaines de rendez-vous à venir.

## 7. Choix techniques notables

- **Concurrence des rendez-vous** : `SELECT … FOR UPDATE` sur le médecin puis sur le patient,
  dans la transaction qui vérifie les chevauchements et insère le rendez-vous
  (`AppointmentService`, `DoctorRepository.findByIdForUpdate`).
- **Refresh tokens** : jetons opaques stockés hachés (SHA-256), rotation à chaque usage.
  Une réutilisation révoque toute la session (`AuthService.refresh`).
- **Contrôle d'accès à deux niveaux** : par rôle (`@PreAuthorize`) et par propriété de la donnée
  (`AccessGuard`). Une ressource d'un tiers renvoie 404 pour ne pas révéler son existence.
- **Confidentialité médicale** : ADMIN et SECRETARY n'ont jamais accès aux consultations ni aux
  dossiers médicaux. Les notes privées du médecin ne sont jamais envoyées au patient.
- **Audit** : lectures médicales, modifications, amendements, paiements et connexions sont journalisés (`audit_logs`).
- **Aucune suppression en cascade** sur les données médicales, et archivage logique des patients.
  Seule exception : les lignes d'une ordonnance, qui en font partie intégrante.
- **Montants** : `DECIMAL(10,2)` et `BigDecimal`. Le statut d'une facture est toujours calculé, jamais saisi.

## 8. Fonctionnalités nécessitant une configuration externe

| Fonction | État | Pour l'activer |
|---|---|---|
| Envoi d'email (mot de passe oublié) | **Non configuré** : le lien est affiché dans la console en profil `dev` | Ajouter `spring-boot-starter-mail` et un serveur SMTP, puis remplacer le log dans `AuthService.forgotPassword` |
| Notifications push (FCM) | **Désactivé** (`app.fcm.enabled=false`). Les jetons d'appareils sont stockés, mais rien n'est envoyé | Créer un projet Firebase et un compte de service, puis ajouter le SDK Admin (voir guide Phase 4) |
| Rappels de rendez-vous | **Actif** : notification interne chaque jour à 18:00 pour les RDV du lendemain | Horaire réglable par `app.reminders.cron` |
