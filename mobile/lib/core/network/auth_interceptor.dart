import 'package:dio/dio.dart';

import '../storage/token_storage.dart';

/// Intercepteur d'authentification.
///
/// - Ajoute `Authorization: Bearer <accessToken>` à chaque requête.
/// - Sur `401 TOKEN_EXPIRED`, renouvelle la session UNE seule fois (les requêtes concurrentes
///   attendent grâce à [QueuedInterceptor]) puis rejoue la requête initiale.
/// - Si le renouvellement échoue (token révoqué, compte désactivé), efface les jetons et
///   prévient l'application via [onSessionExpired].
class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor({
    required this.storage,
    required this.refreshDio,
    required this.retryDio,
    required this.onSessionExpired,
  });

  final TokenStorage storage;

  /// Client sans intercepteur, dédié à POST /auth/refresh (évite toute récursion).
  final Dio refreshDio;

  /// Client utilisé pour rejouer la requête après renouvellement.
  final Dio retryDio;

  final void Function() onSessionExpired;

  static const _retriedFlag = 'auth_retried';
  static const _publicPaths = ['/auth/login', '/auth/register', '/auth/refresh', '/auth/forgot-password',
    '/auth/reset-password'];

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    if (!_publicPaths.any(options.path.endsWith)) {
      final token = await storage.readAccessToken();
      if (token != null) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final response = err.response;
    final options = err.requestOptions;
    final code = response?.data is Map ? (response!.data as Map)['error'] : null;

    final isAuthError = response?.statusCode == 401 && !_publicPaths.any(options.path.endsWith);
    if (!isAuthError) {
      return handler.next(err);
    }
    if (code == 'ACCOUNT_DISABLED' || options.extra[_retriedFlag] == true) {
      await _expire();
      return handler.next(err);
    }
    if (code != 'TOKEN_EXPIRED') {
      await _expire();
      return handler.next(err);
    }

    // Une autre requête a peut-être déjà renouvelé le token pendant que celle-ci attendait.
    final usedToken = (options.headers['Authorization'] as String?)?.replaceFirst('Bearer ', '');
    var currentToken = await storage.readAccessToken();
    if (currentToken == null) {
      return handler.next(err);
    }
    if (currentToken == usedToken) {
      final refreshed = await _refresh();
      if (!refreshed) {
        await _expire();
        return handler.next(err);
      }
      currentToken = await storage.readAccessToken();
    }

    try {
      options.headers['Authorization'] = 'Bearer $currentToken';
      options.extra[_retriedFlag] = true;
      final retried = await retryDio.fetch<dynamic>(options);
      return handler.resolve(retried);
    } on DioException catch (e) {
      return handler.next(e);
    }
  }

  Future<bool> _refresh() async {
    final refreshToken = await storage.readRefreshToken();
    if (refreshToken == null) return false;
    try {
      final response = await refreshDio.post<Map<String, dynamic>>('/auth/refresh', data: {
        'refreshToken': refreshToken,
      });
      final data = response.data!;
      await storage.saveTokens(
        accessToken: data['accessToken'] as String,
        refreshToken: data['refreshToken'] as String,
      );
      return true;
    } on DioException {
      return false;
    }
  }

  Future<void> _expire() async {
    await storage.clearTokens();
    onSessionExpired();
  }
}
