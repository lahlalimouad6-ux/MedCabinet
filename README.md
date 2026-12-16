# MediCabinet

Application de gestion de cabinet médical : comptes et 4 rôles (ADMIN, DOCTOR, SECRETARY, PATIENT),
patients, médecins et horaires, rendez-vous, consultations et dossier médical, ordonnances PDF,
facturation en MAD, notifications et tableaux de bord.

Projet de fin d'études, 5e année Génie Informatique (EMSI).

| Partie | Technologie | Documentation |
|---|---|---|
| Base de données | MySQL de XAMPP (serveur MariaDB 10.6), schéma géré par Flyway | [backend/README.md](backend/README.md) |
| API REST | Spring Boot 4.2, Java 21, JWT + refresh tokens | [backend/README.md](backend/README.md) |
| Application | Flutter 3.50 : **Google Chrome**, Android, iOS | [mobile/README.md](mobile/README.md) |
| Conception | Analyse fonctionnelle, architecture, modèle de données, UML | [docs/conception/](docs/conception/) |
| Tests manuels de l'API | Collection Postman | [docs/postman/](docs/postman/) |

## Démarrage rapide (Windows, dans VS Code)

1. **Base** : XAMPP Control Panel > MySQL > *Start*.
2. **Backend** : `backend\start-backend.cmd` (attendre `Started MediCabinetApplication`).
   Configuration préalable : copier `backend/.env.example` en `backend/.env` et le remplir
   (base, `JWT_SECRET`, compte ADMIN) ; voir [backend/README.md](backend/README.md), sections 2 et 3.
3. **Application** : *Exécuter et déboguer* > **MediCabinet - Chrome (web)** > F5.
   Elle s'ouvre dans Chrome sur <http://localhost:5000>.

Au premier démarrage, la base ne contient que le compte **ADMIN** de `backend/.env`. Aucun compte
ni donnée de démonstration : l'administrateur crée les médecins (et leurs horaires), la secrétaire
et les patients depuis l'application ([backend/README.md](backend/README.md), section 6).

## Vérifications

| Commande | Résultat attendu |
|---|---|
| `cd backend && .\mvnw.cmd test` | 56 tests JUnit (base `medicabinet_test`) |
| `backend\start-backend.cmd smoke` puis `node backend\scripts\smoke-test.mjs` | 84 vérifications de bout en bout (base de test) |
| `cd mobile && flutter analyze && flutter test` | 0 problème, 220 tests dont l'ouverture de chaque écran pour chaque rôle |

Les tests n'écrivent jamais dans la base réelle `medicabinet`.

## Fonctions nécessitant une configuration externe

| Fonction | État |
|---|---|
| Email « mot de passe oublié » | Prêt : renseigner `SMTP_*` dans `backend/.env` ([backend/README.md](backend/README.md), section 8) |
| Notifications push (Firebase) | Désactivées ; notifications internes actives. Procédure : [docs/guides/firebase.md](docs/guides/firebase.md) |
