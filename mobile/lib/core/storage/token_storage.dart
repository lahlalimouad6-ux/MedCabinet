import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Stockage clé-valeur abstrait (remplaçable en test par [MemoryStore]).
abstract class KeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Stockage chiffré : Android Keystore / iOS Keychain (flutter_secure_storage).
class SecureStore implements KeyValueStore {
  SecureStore([FlutterSecureStorage? storage]) : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) => _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Stockage en mémoire (tests automatisés).
class MemoryStore implements KeyValueStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

/// Jetons de session et préférences simples. Les jetons ne sont jamais stockés en clair.
class TokenStorage {
  TokenStorage([KeyValueStore? store]) : _store = store ?? SecureStore();

  final KeyValueStore _store;

  static const _accessKey = 'access_token';
  static const _refreshKey = 'refresh_token';
  static const _onboardingKey = 'onboarding_seen';

  /// Copie en mémoire pour éviter une lecture chiffrée à chaque requête.
  String? _accessCache;

  Future<String?> readAccessToken() async => _accessCache ??= await _store.read(_accessKey);

  Future<String?> readRefreshToken() => _store.read(_refreshKey);

  Future<void> saveTokens({required String accessToken, required String refreshToken}) async {
    _accessCache = accessToken;
    await _store.write(_accessKey, accessToken);
    await _store.write(_refreshKey, refreshToken);
  }

  Future<void> clearTokens() async {
    _accessCache = null;
    await _store.delete(_accessKey);
    await _store.delete(_refreshKey);
  }

  Future<bool> isOnboardingSeen() async => (await _store.read(_onboardingKey)) == 'true';

  Future<void> setOnboardingSeen() => _store.write(_onboardingKey, 'true');
}

final tokenStorageProvider = Provider<TokenStorage>((ref) => TokenStorage());

/// Indique si l'onboarding a déjà été vu. Valeur initiale lue au démarrage (main.dart).
class OnboardingSeen extends Notifier<bool> {
  OnboardingSeen([this.initial = false]);

  final bool initial;

  @override
  bool build() => initial;

  Future<void> markSeen() async {
    await ref.read(tokenStorageProvider).setOnboardingSeen();
    state = true;
  }
}

final onboardingSeenProvider = NotifierProvider<OnboardingSeen, bool>(OnboardingSeen.new);
