import 'package:dio/dio.dart';

import '../config/env.dart';

/// Erreur métier ou technique présentée à l'utilisateur.
///
/// Toutes les erreurs HTTP sont converties dans ce format unique, à partir de la réponse
/// `ApiError` du backend (`{status, error, message, fieldErrors}`).
class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.code = 'UNKNOWN',
    this.fieldErrors = const {},
  });

  final int? statusCode;
  final String code;
  final String message;

  /// Erreurs de validation par champ (nom du champ -> message).
  final Map<String, String> fieldErrors;

  bool get isNetwork => code == 'NETWORK_ERROR' || code == 'TIMEOUT';
  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound => statusCode == 404;

  /// Message complet, incluant le détail des champs invalides.
  String get displayMessage {
    if (fieldErrors.isEmpty) return message;
    return '$message\n${fieldErrors.values.map((m) => '• $m').join('\n')}';
  }

  factory ApiException.fromDio(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const ApiException(
          code: 'TIMEOUT',
          message: 'Le serveur met trop de temps à répondre. Réessayez.',
        );
      case DioExceptionType.connectionError:
        return const ApiException(
          code: 'NETWORK_ERROR',
          message: 'Impossible de joindre le serveur (${Env.apiBaseUrl}). '
              'Vérifiez votre connexion et que le backend est démarré.',
        );
      case DioExceptionType.cancel:
        return const ApiException(code: 'CANCELLED', message: 'Requête annulée.');
      case DioExceptionType.badCertificate:
        return const ApiException(code: 'BAD_CERTIFICATE', message: 'Certificat du serveur invalide.');
      default:
        break;
    }
    if (e.error is ApiException) return e.error! as ApiException;
    final response = e.response;
    if (response == null) {
      return ApiException(code: 'NETWORK_ERROR', message: 'Erreur réseau : ${e.message ?? 'inconnue'}.');
    }
    return ApiException.fromResponse(response.statusCode, response.data);
  }

  factory ApiException.fromResponse(int? status, Object? data) {
    if (data is Map) {
      final fields = <String, String>{};
      final raw = data['fieldErrors'];
      if (raw is List) {
        for (final item in raw) {
          if (item is Map && item['field'] != null) {
            fields[item['field'].toString()] = item['message']?.toString() ?? 'Valeur invalide';
          }
        }
      }
      return ApiException(
        statusCode: status,
        code: data['error']?.toString() ?? 'HTTP_$status',
        message: data['message']?.toString() ?? _defaultMessage(status),
        fieldErrors: fields,
      );
    }
    return ApiException(statusCode: status, code: 'HTTP_$status', message: _defaultMessage(status));
  }

  static String _defaultMessage(int? status) => switch (status) {
        400 => 'Requête invalide.',
        401 => 'Authentification requise.',
        403 => 'Accès refusé.',
        404 => 'Ressource introuvable.',
        409 => 'Conflit avec des données existantes.',
        422 => 'Opération refusée par les règles du cabinet.',
        _ when status != null && status >= 500 => 'Erreur du serveur. Réessayez plus tard.',
        _ => 'Une erreur est survenue.',
      };

  /// Convertit n'importe quelle erreur en [ApiException].
  static ApiException from(Object error) {
    if (error is ApiException) return error;
    if (error is DioException) return ApiException.fromDio(error);
    if (error is String) return ApiException(message: error);
    return ApiException(message: 'Erreur inattendue : $error');
  }

  @override
  String toString() => 'ApiException($statusCode, $code, $message)';
}
