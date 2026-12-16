# MediCabinet — Activer les notifications push (Firebase Cloud Messaging)

> **État actuel : désactivé** (`app.fcm.enabled=false`). Les notifications **internes** fonctionnent
> sans Firebase : liste des notifications, badge du nombre de non lues, « tout marquer comme lu »,
> rappel automatique la veille de chaque rendez-vous (18:00). Ce guide décrit les étapes pour ajouter
> en plus des notifications push sur les appareils. **Il n'a pas été exécuté sur ce projet** : il
> demande un projet Firebase créé sur votre compte Google.

## 1. Ce qui existe déjà dans le code

| Élément | Emplacement | Rôle |
|---|---|---|
| Table `device_tokens` | migration `V1__create_users_and_auth.sql` | Jeton FCM de chaque appareil, rattaché à un utilisateur |
| `POST /api/notifications/device-token` | `NotificationController.registerDevice` | Enregistre `{ "token": "...", "platform": "ANDROID" \| "IOS" \| "WEB" }` |
| Purge à la suppression d'un compte | `DeviceTokenRepository.deleteByUserId` (appelé par `UserService.delete`) | **À compléter** : supprimer aussi le jeton de l'appareil à la déconnexion (`POST /api/auth/logout`), sinon un appareil déconnecté continuerait à recevoir les push |
| Point d'envoi | `NotificationService.notify(...)` | Chaque notification interne y est créée ; c'est là qu'il faut ajouter l'envoi push |
| Interrupteur | `app.fcm.enabled` (`application.yml`) | `false` par défaut |

## 2. Créer le projet Firebase

1. Ouvrir <https://console.firebase.google.com> et créer un projet (ex. `medicabinet`).
2. **Paramètres du projet > Comptes de service > Générer une nouvelle clé privée** : un fichier
   JSON est téléchargé. C'est un secret : le placer hors du dépôt, par exemple
   `C:\Users\HP\medicabinet-secrets\firebase-admin.json`, et ne **jamais** le committer.
3. Ajouter les applications clientes :
   - **Android** : nom de paquet `ma.medicabinet.medicabinet`, puis télécharger `google-services.json`.
   - **Web** : enregistrer une application web, puis dans *Cloud Messaging > Certificats Web push*,
     générer une paire de clés (clé VAPID publique).

## 3. Backend (Spring Boot)

1. Ajouter la dépendance dans `backend/pom.xml` :
   ```xml
   <dependency>
       <groupId>com.google.firebase</groupId>
       <artifactId>firebase-admin</artifactId>
       <version><!-- dernière version publiée sur Maven Central --></version>
   </dependency>
   ```
2. Dans `backend/.env` :
   ```properties
   FCM_ENABLED=true
   GOOGLE_APPLICATION_CREDENTIALS=C:/Users/HP/medicabinet-secrets/firebase-admin.json
   ```
   et dans `application.yml` : `app.fcm.enabled: ${FCM_ENABLED:false}`.
3. Créer un composant `FcmGateway` (paquet `notification`) actif seulement si `app.fcm.enabled=true` :
   initialiser `FirebaseApp` avec `GoogleCredentials.getApplicationDefault()`, puis pour chaque
   `DeviceToken` du destinataire, envoyer un `Message` (`setToken`, `setNotification(titre, message)`)
   avec `FirebaseMessaging.getInstance().send(...)`.
4. Dans `NotificationService.notify`, remplacer le message de log par l'appel à `FcmGateway`,
   **après la validation de la transaction** (comme l'envoi d'email dans `AuthService`), et supprimer
   les jetons que Firebase signale comme invalides (`UNREGISTERED`).
5. Le contenu d'une notification push ne doit contenir **aucune donnée médicale** (le message
   s'affiche sur l'écran verrouillé) : se limiter au titre et à un message générique
   (« Nouvelle ordonnance disponible »).

## 4. Application Flutter

1. Ajouter les paquets : `flutter pub add firebase_core firebase_messaging`, puis configurer avec
   `dart pub global activate flutterfire_cli` et `flutterfire configure` (génère `firebase_options.dart`).
2. Android : placer `google-services.json` dans `mobile/android/app/` et appliquer le plugin
   `com.google.gms.google-services` dans les fichiers Gradle.
3. Web : créer `mobile/web/firebase-messaging-sw.js` (service worker de réception) et passer la clé
   VAPID à `FirebaseMessaging.instance.getToken(vapidKey: ...)`. Le navigateur demande alors
   l'autorisation d'afficher des notifications.
4. Après la connexion (`AuthController.login`), demander l'autorisation, récupérer le jeton puis
   l'envoyer à `POST /api/notifications/device-token` avec la plateforme (`ANDROID`, `IOS` ou `WEB`).
5. Écouter `FirebaseMessaging.onMessage` pour rafraîchir le badge (`unreadCountProvider`) quand
   l'application est ouverte.

## 5. Vérification

1. Démarrer le backend : la console doit afficher l'initialisation de Firebase, sans erreur.
2. Se connecter sur Chrome en tant que patient et accepter les notifications.
3. Depuis un compte secrétaire, confirmer un rendez-vous de ce patient : une notification push
   doit apparaître, en plus de la notification interne.

Tant que ces étapes ne sont pas faites et vérifiées, les notifications push doivent être présentées
comme **non configurées** (c'est ce qu'affiche l'écran Paramètres).
