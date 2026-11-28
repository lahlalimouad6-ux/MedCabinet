# MediCabinet — Application mobile (Flutter)

Application Android / iOS de gestion de cabinet médical, connectée à l'API Spring Boot
(`../backend`). Aucune donnée n'est stockée en dur : tout provient de l'API REST.

| Élément | Choix (versions résolues le 27/11/2026) |
|---|---|
| SDK | Flutter 3.50.1 / Dart 3.14 |
| Design | Material 3 via `material_ui` 1.11 (le paquet qui remplace `package:flutter/material.dart`) |
| État | `flutter_riverpod` 3.5 |
| HTTP | `dio` 5.11 + intercepteur JWT avec renouvellement automatique |
| Stockage des jetons | `flutter_secure_storage` 11.2 (Android Keystore / iOS Keychain) |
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

## 3. Lancer sur un téléphone Android en USB (recommandé)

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
| Émulateur Android | `flutter run` (valeur par défaut `http://10.0.2.2:8080/api`). Nécessite une image système et un AVD, non installés sur ce poste |
| Simulateur iOS (macOS uniquement) | `flutter run --dart-define=API_BASE_URL=http://localhost:8080/api` |
| Production | `flutter build apk --release --dart-define=API_BASE_URL=https://votre-domaine/api` (HTTPS obligatoire) |

Le trafic HTTP non chiffré est autorisé **uniquement dans les builds debug**
(`android/app/src/debug/AndroidManifest.xml`). Une build release exige HTTPS.

## 4. Comptes de démonstration (données fictives)

En mode debug, l'écran de connexion propose des boutons qui remplissent automatiquement
les comptes de démonstration (mot de passe `Demo@2026`) :

| Rôle | Email |
|---|---|
| Secrétaire | `secretaire@demo.medicabinet.ma` |
| Médecin | `dr.alaoui@demo.medicabinet.ma` |
| Patient | `patient@demo.medicabinet.ma` |
| Admin | `admin@medicabinet.ma` (mot de passe défini dans `backend/.env`) |

## 5. Tests

```bash
cd mobile
flutter analyze      # analyse statique : 0 problème
flutter test         # 34 tests
```

| Fichier | Ce qui est vérifié |
|---|---|
| `test/core/validators_test.dart` | Validation des formulaires (email, mot de passe, téléphone, montants), formatage en DH et des dates API |
| `test/core/api_client_test.dart` | Erreur réseau, timeout, erreurs métier 409 et 400 par champ ; intercepteur JWT : ajout du Bearer, **token expiré renouvelé puis requête rejouée**, refresh refusé, compte désactivé, 403 sans déconnexion ; désérialisation d'une page de rendez-vous |
| `test/core/navigation_test.dart` | Redirections (splash, onboarding, connexion, accueil), accès interdit selon le rôle, onglets par rôle |
| `test/features/login_screen_test.dart` | Tests de widgets : onboarding puis connexion, lien d'inscription, champs obligatoires, **connexion invalide** |
| `test/features/pdf_documents_test.dart` | Génération des PDF (ordonnance avec plusieurs médicaments, facture avec paiements), nettoyage des caractères |

## 6. Limites connues

- **Notifications push (FCM)** : non configurées. Les notifications internes (liste, badge,
  « tout marquer lu ») fonctionnent. L'intégration Firebase est décrite pour la Phase 4.
- **Mot de passe oublié** : sans serveur d'email, le jeton s'affiche dans la console du
  backend (profil dev). On le colle ensuite dans l'écran « J'ai un jeton de réinitialisation ».
- **iOS** : le code est compatible, mais la compilation et le test demandent un Mac avec Xcode.
- **Ordonnances PDF** : générées à titre de démonstration. Leur validité juridique demande la
  conformité aux exigences réglementaires applicables (mention présente sur le document).
