/// Configuration d'environnement, fournie à la compilation avec `--dart-define`.
///
/// | Cible                                   | API_BASE_URL                         |
/// |-----------------------------------------|--------------------------------------|
/// | Émulateur Android (défaut)              | http://10.0.2.2:8080/api             |
/// | Téléphone USB + `adb reverse tcp:8080`  | http://localhost:8080/api            |
/// | Téléphone en Wi-Fi                      | `http://IP_DU_PC:8080/api`           |
/// | Production                              | `https://domaine/api` (HTTPS)        |
///
/// Depuis un téléphone, `localhost` désigne le téléphone lui-même et non le PC :
/// il faut soit `adb reverse`, soit l'adresse IP du PC sur le réseau local.
class Env {
  const Env._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080/api',
  );

  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 20);
}
