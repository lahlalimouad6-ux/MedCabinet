# MediCabinet — Application mobile (Flutter)

Application de gestion de cabinet médical, connectée à l'API Spring Boot (`../backend`) :
**navigateur web (Google Chrome)**, Android et iOS avec le même code. Aucune donnée n'est stockée
en dur : tout provient de l'API REST et de la base MySQL (MariaDB XAMPP).

| Élément | Choix (versions résolues le 27/11/2026) |
|---|---|
| SDK | Flutter 3.50.1 / Dart 3.14 |
| Design | Material 3 via `material_ui` 1.11 (le paquet qui remplace `package:flutter/material.dart`) |
| État | `flutter_riverpod` 3.5 |
| HTTP | `dio` 5.11 + intercepteur JWT avec renouvellement automatique |
| Stockage des jetons | `flutter_secure_storage` 11.2 (Android Keystore / iOS Keychain / navigateur : WebCrypto) |
| Navigation | `go_router` 18.1 : redirections selon la session et le rôle |
| Graphiques | `fl_chart` 1.3 |
| Calendrier | `table_calendar` 3.3 |
| PDF | `pdf` 3.13 + `printing` 5.15 (aperçu, impression, partage / enregistrement) |

`image_picker` n'est pas utilisé : aucune fonctionnalité du cahier des charges ne demande de pièce jointe.

## 1. Architecture

```
lib/
├── main.dart, app.dart          # démarrage, thème, routeur, traductions françaises
├── core/
│   ├── config/env.dart          # API_BASE_URL (--dart-define)
│   ├── network/                 # Dio, AuthInterceptor (JWT + refresh), ApiException, PageResult
│   ├── storage/token_storage.dart
│   ├── router/                  # GoRouter, redirections, garde par rôle
│   ├── theme/                   # couleurs MediCabinet, thème Material 3
│   ├── utils/                   # formatage (dates, DH), validateurs
│   └── widgets/                 # composants réutilisables (états, cartes, formulaires, liste paginée)
└── features/<module>/
    ├── data/                    # modèles (désérialisation JSON) + repository (appels API)
    ├── application/             # logique applicative (session, génération PDF)
    └── presentation/            # écrans et widgets
```

Modules : `auth`, `dashboard`, `patients`, `doctors`, `appointments`, `consultations`,
`prescriptions`, `invoices`, `notifications`, `users`, `profile`, `settings`, `shell`.

Les **permissions sont appliquées par le backend**. Le masquage des boutons et la garde de
navigation (`RouteGuard`) ne sont qu'un confort d'interface.

### Écrans

| # | Écran | Fichier |
|---|---|---|
| 1-5 | Splash, Onboarding, Connexion, Inscription patient, Mot de passe oublié / réinitialisation | `features/auth/presentation/` |
| 6-9 | Tableaux de bord Admin, Médecin, Secrétaire, Patient | `features/dashboard/presentation/dashboard_screen.dart` |
| 10-12 | Liste, détail, formulaire patient | `features/patients/presentation/` |
| 13-14 | Liste, détail médecin (+ formulaire, éditeur d'horaires) | `features/doctors/presentation/` |
| 15-17 | Calendrier, création / déplacement, détail du rendez-vous | `features/appointments/presentation/` |
| 18-19 | Consultation, dossier médical (+ « Mon dossier » patient) | `features/consultations/presentation/` |
| 20 | Ordonnance (rédaction, détail, PDF) | `features/prescriptions/presentation/` |
| 21-22 | Factures, détail facture (paiement, PDF) | `features/invoices/presentation/` |
| 23 | Notifications | `features/notifications/presentation/` |
| 24 | Profil (informations, mot de passe, déconnexion) | `features/profile/presentation/` |
| 25 | Paramètres (paramètres du cabinet pour l'ADMIN) | `features/settings/presentation/` |
| + | Comptes (ADMIN), journal d'audit, menu « Plus » | `features/users/`, `features/shell/` |

### Barre de navigation par rôle

| Rôle | Onglets |
|---|---|
| ADMIN | Accueil · Comptes · Médecins · Patients · Plus |
| DOCTOR | Accueil · Planning · Patients · Alertes · Profil |
| SECRETARY | Accueil · Rendez-vous · Patients · Factures · Profil |
| PATIENT | Accueil · Rendez-vous · Dossier · Factures · Profil |

## 2. Prérequis (sans Android Studio)

- Flutter SDK, installé dans `C:\Users\HP\Desktop\flutter\flutter`. Ajouter `...\flutter\bin` au PATH,
  puis redémarrer VS Code.
- VS Code avec l'extension **Flutter**.
- JDK 21 (`JAVA_HOME`).
- Android SDK minimal en ligne de commande, dans `%LOCALAPPDATA%\Android\Sdk` :
  cmdline-tools, platform-tools (adb), `platforms;android-36`, `build-tools;36.0.0` et
  `ndk;28.2.13676358`. Le SDK est déclaré à Flutter par `flutter config --android-sdk`.
- **Avast** : le fichier `%USERPROFILE%\.gradle\gradle.properties` contient
  `systemProp.javax.net.ssl.trustStoreType=Windows-ROOT`, sinon Gradle ne peut rien télécharger.

Vérification : `flutter doctor` doit afficher `[√] Android toolchain`. Les erreurs
« Visual Studio » (applications Windows de bureau) peuvent être ignorées.

## 3. Lancer dans Google Chrome (sans émulateur)

1. Démarrer MySQL dans le XAMPP Control Panel.
2. Démarrer le backend : `backend\start-backend.cmd` (attendre `Started MediCabinetApplication`).
3. Dans VS Code : *Exécuter et déboguer* (Ctrl+Shift+D) > **MediCabinet - Chrome (web)** > F5.
   En ligne de commande :
   ```bash
   cd mobile
   flutter run -d chrome --web-port 5000 --dart-define=API_BASE_URL=http://localhost:8080/api
   ```
4. L'application s'ouvre sur **http://localhost:5000**. Se connecter avec le compte ADMIN de
   `backend/.env`, puis créer les comptes du cabinet (voir section 4).

Le **port 5000 est obligatoire** : c'est l'origine autorisée par le backend
(`CORS_ALLOWED_ORIGINS` dans `backend/.env`). Fermer la fenêtre Chrome ouverte par Flutter arrête
l'application ; relancer alors F5. Pour une version compilée servie par n'importe quel serveur web :
`flutter build web --dart-define=API_BASE_URL=http://localhost:8080/api` (dossier `build/web`).

## 3 bis. Lancer sur un téléphone Android en USB

1. Sur le téléphone, activer les **Options pour les développeurs** (taper 7 fois sur « Numéro de build »),
   puis activer le **Débogage USB**.
2. Brancher le téléphone et accepter l'autorisation de débogage qui s'affiche.
3. Vérifier qu'il est détecté :
   ```bash
   adb devices          # %LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe
   flutter devices
   ```
   `platform-tools` est dans le PATH utilisateur. Si `adb` n'est « pas reconnu », redémarrez
   complètement VS Code, ou utilisez le chemin complet :
   `& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" devices`.
   Le téléphone doit apparaître avec l'état `device`. `unauthorized` signifie que l'autorisation
   n'a pas encore été acceptée sur le téléphone.
4. Rediriger le port du backend vers le PC. Cette commande est à refaire **à chaque branchement** :
   ```bash
   adb reverse tcp:8080 tcp:8080
   ```
   Le `localhost:8080` du téléphone désigne alors le backend du PC. Il n'y a ni IP ni pare-feu à configurer.
5. Démarrer le backend (`cd backend && .\mvnw.cmd spring-boot:run`).
6. Dans VS Code : *Exécuter et déboguer* (Ctrl+Shift+D) > **MediCabinet - Téléphone USB (adb reverse)** > F5.
   En ligne de commande :
   ```bash
   cd mobile
   flutter run --dart-define=API_BASE_URL=http://localhost:8080/api
   ```

### Autres cibles

| Cible | Commande |
|---|---|
| Téléphone en Wi-Fi | `flutter run --dart-define=API_BASE_URL=http://IP_DU_PC:8080/api`. Trouver l'IP avec `ipconfig`, puis ouvrir le port 8080 dans le pare-feu Windows (PowerShell administrateur) : `New-NetFirewallRule -DisplayName "MediCabinet API" -Direction Inbound -Protocol TCP -LocalPort 8080 -Action Allow -Profile Private` |
| Émulateur Android | `flutter run` (valeur par défaut sur mobile : `http://10.0.2.2:8080/api` ; sur le web : `http://localhost:8080/api`). Nécessite une image système et un AVD, non installés sur ce poste |
| Simulateur iOS (macOS uniquement) | `flutter run --dart-define=API_BASE_URL=http://localhost:8080/api` |
| Production | `flutter build apk --release --dart-define=API_BASE_URL=https://votre-domaine/api` (HTTPS obligatoire) |

Le trafic HTTP non chiffré est autorisé **uniquement dans les builds debug**
(`android/app/src/debug/AndroidManifest.xml`). Une build release exige HTTPS.

## 4. Comptes

Aucun compte de démonstration : la base réelle démarre avec le seul compte **ADMIN** défini dans
`backend/.env` (`ADMIN_EMAIL` / `ADMIN_PASSWORD`). L'administrateur crée ensuite les comptes depuis
l'onglet **Comptes** > **Nouveau** :

1. **Paramètres** du cabinet (Plus > Paramètres) : nom, adresse, téléphone, tarif par défaut.
2. **Médecins** (Nouveau > Médecin), puis leurs **horaires** depuis leur fiche : sans horaires,
   aucun créneau n'est proposé.
3. **Secrétaire** (Nouveau > Secrétaire / administrateur).
4. **Patients** : créés par la secrétaire (puis « Créer l'accès en ligne » sur la fiche), ou
   auto-inscription depuis l'écran de connexion (« Créer un compte »).

Chaque utilisateur peut changer son mot de passe dans **Profil**.

## 5. Tests

```bash
cd mobile
flutter analyze      # analyse statique : 0 problème
flutter test         # 220 tests (dont 186 ouvertures d'écrans)
```

| Fichier | Ce qui est vérifié |
|---|---|
| `test/core/validators_test.dart` | Validation des formulaires (email, mot de passe, téléphone, montants), formatage en DH et des dates API |
| `test/core/api_client_test.dart` | Erreur réseau, timeout, erreurs métier 409 et 400 par champ ; intercepteur JWT : ajout du Bearer, **token expiré renouvelé puis requête rejouée**, refresh refusé, compte désactivé, 403 sans déconnexion ; désérialisation d'une page de rendez-vous |
| `test/core/navigation_test.dart` | Redirections (splash, onboarding, connexion, accueil), accès interdit selon le rôle, onglets par rôle |
| `test/features/login_screen_test.dart` | Tests de widgets : onboarding puis connexion, lien d'inscription, champs obligatoires, **connexion invalide** |
| `test/features/pdf_documents_test.dart` | Génération des PDF (ordonnance avec plusieurs médicaments, facture avec paiements), nettoyage des caractères |
| `test/features/all_screens_test.dart` | **Chaque écran** de chaque rôle, en taille téléphone (390 px) et navigateur (1280 px), avec des réponses réelles de l'API ; plus le cas « cabinet vide » (ADMIN seul). Échoue à toute exception Flutter (débordement, contrainte invalide...) |

Les réponses utilisées par `all_screens_test.dart` sont dans `test/fixtures/` (données de test
générées par le script de fumée, aucune donnée réelle). Pour les régénérer après un changement d'API :

```powershell
backend\start-backend.cmd smoke                     # base de TEST vidée
node mobile\tool\capture_screen_fixtures.mjs --empty # cabinet vide (avant le script de fumée)
node backend\scripts\smoke-test.mjs                  # remplit la base de test
node mobile\tool\capture_screen_fixtures.mjs         # 4 rôles avec données
```

## 6. Limites connues

- **Notifications push (FCM)** : non configurées. Les notifications internes (liste, badge,
  « tout marquer lu », rappels de la veille) fonctionnent. Procédure : [docs/guides/firebase.md](../docs/guides/firebase.md).
- **Mot de passe oublié** : l'email (lien + jeton) part dès que SMTP est configuré dans
  `backend/.env` (voir backend/README.md, section 8). Sans SMTP, le lien s'affiche dans la console
  du backend (profil dev) ; l'administrateur peut aussi définir un nouveau mot de passe (Comptes > modifier).
- **iOS** : le code est compatible, mais la compilation et le test demandent un Mac avec Xcode.
- **Ordonnances PDF** : leur validité juridique demande la conformité aux exigences
  réglementaires applicables (mention présente sur le document).
- **Web** : sur Chrome, « Télécharger / partager » un PDF le télécharge ; l'impression ouvre la
  boîte d'impression du navigateur.
