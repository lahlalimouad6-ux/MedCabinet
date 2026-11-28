import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/token_storage.dart';
import '../data/auth_models.dart';
import '../data/auth_repository.dart';

/// État de la session.
sealed class AuthState {
  const AuthState();
}

/// Au démarrage, pendant la vérification des jetons stockés.
class AuthUnknown extends AuthState {
  const AuthUnknown();
}

class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated({this.message});

  /// Message à afficher sur l'écran de connexion (ex. session expirée).
  final String? message;
}

class AuthAuthenticated extends AuthState {
  const AuthAuthenticated(this.user);

  final SessionUser user;
}

/// Gestion de la session : restauration, connexion, inscription, déconnexion, expiration.
class AuthController extends Notifier<AuthState> {
  /// Dernier utilisateur connecté : évite une erreur dans les écrans encore affichés
  /// pendant la transition vers l'écran de connexion.
  SessionUser? lastUser;

  @override
  set state(AuthState value) {
    if (value is AuthAuthenticated) lastUser = value.user;
    super.state = value;
  }

  @override
  AuthState build() {
    final subscription = ref.read(sessionEventsProvider).expired.listen((_) => _onSessionExpired());
    ref.onDispose(subscription.cancel);
    Future.microtask(_restore);
    return const AuthUnknown();
  }

  AuthRepository get _repository => ref.read(authRepositoryProvider);
  TokenStorage get _storage => ref.read(tokenStorageProvider);

  Future<void> _restore() async {
    final token = await _storage.readAccessToken();
    if (token == null) {
      state = const AuthUnauthenticated();
      return;
    }
    try {
      state = AuthAuthenticated(await _repository.me());
    } on ApiException catch (e) {
      if (e.isNetwork) {
        // Serveur injoignable : on garde les jetons mais on renvoie vers la connexion avec le motif.
        state = AuthUnauthenticated(message: e.message);
      } else {
        await _storage.clearTokens();
        state = const AuthUnauthenticated();
      }
    }
  }

  Future<void> login(String email, String password) async {
    final result = await _repository.login(email, password);
    await _storage.saveTokens(accessToken: result.accessToken, refreshToken: result.refreshToken);
    state = AuthAuthenticated(result.user);
  }

  Future<void> register(RegisterData data) async {
    final result = await _repository.register(data);
    await _storage.saveTokens(accessToken: result.accessToken, refreshToken: result.refreshToken);
    state = AuthAuthenticated(result.user);
  }

  /// Recharge le profil après une modification.
  Future<void> refreshProfile() async {
    if (state is AuthAuthenticated) state = AuthAuthenticated(await _repository.me());
  }

  Future<void> logout() async {
    final refreshToken = await _storage.readRefreshToken();
    if (refreshToken != null) {
      try {
        await _repository.logout(refreshToken);
      } on ApiException {
        // Déconnexion locale même si le serveur est injoignable.
      }
    }
    await _storage.clearTokens();
    state = const AuthUnauthenticated();
  }

  void _onSessionExpired() {
    if (state is AuthAuthenticated) {
      state = const AuthUnauthenticated(message: 'Votre session a expiré. Veuillez vous reconnecter.');
    }
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);

/// Utilisateur connecté. À utiliser uniquement dans les écrans protégés.
final currentUserProvider = Provider<SessionUser>((ref) {
  final state = ref.watch(authControllerProvider);
  if (state is AuthAuthenticated) return state.user;
  final last = ref.read(authControllerProvider.notifier).lastUser;
  if (last != null) return last;
  throw StateError('Aucun utilisateur connecté');
});
