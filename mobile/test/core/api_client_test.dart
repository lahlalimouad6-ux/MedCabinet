import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medicabinet/core/network/api_call.dart';
import 'package:medicabinet/core/network/api_exception.dart';
import 'package:medicabinet/core/network/auth_interceptor.dart';
import 'package:medicabinet/core/storage/token_storage.dart';
import 'package:medicabinet/features/appointments/data/appointment_models.dart';
import 'package:medicabinet/features/appointments/data/appointment_repository.dart';

import '../support/fake_adapter.dart';

/// Construit un client Dio équipé de l'intercepteur d'authentification, sur un adaptateur factice.
({Dio dio, TokenStorage storage, FakeAdapter adapter, List<int> expired}) _client(
    FakeReply Function(RequestOptions) handler) {
  final adapter = FakeAdapter(handler);
  final storage = TokenStorage(MemoryStore());
  final plain = Dio(BaseOptions(baseUrl: 'http://test/api'))..httpClientAdapter = adapter;
  final dio = Dio(BaseOptions(baseUrl: 'http://test/api'))..httpClientAdapter = adapter;
  final expired = <int>[];
  dio.interceptors.add(AuthInterceptor(
    storage: storage,
    refreshDio: plain,
    retryDio: plain,
    onSessionExpired: () => expired.add(1),
  ));
  return (dio: dio, storage: storage, adapter: adapter, expired: expired);
}

void main() {
  group('ApiException (gestion des erreurs HTTP)', () {
    test('erreur réseau -> NETWORK_ERROR lisible', () async {
      final dio = Dio(BaseOptions(baseUrl: 'http://test/api'))..httpClientAdapter = OfflineAdapter();
      await expectLater(
        dio.getJson('/patients'),
        throwsA(isA<ApiException>().having((e) => e.isNetwork, 'isNetwork', true)),
      );
    });

    test('timeout -> TIMEOUT', () {
      final e = ApiException.fromDio(DioException.receiveTimeout(
          timeout: const Duration(seconds: 1), requestOptions: RequestOptions(path: '/x')));
      expect(e.code, 'TIMEOUT');
      expect(e.isNetwork, isTrue);
    });

    test('409 du backend -> code et message métier conservés', () async {
      final dio = Dio(BaseOptions(baseUrl: 'http://test/api'))
        ..httpClientAdapter = FakeAdapter((_) => (409, {
              'status': 409,
              'error': 'APPOINTMENT_CONFLICT',
              'message': 'Le médecin a déjà un rendez-vous sur ce créneau.',
            }));
      await expectLater(
        dio.postJson('/appointments', {}),
        throwsA(isA<ApiException>()
            .having((e) => e.statusCode, 'status', 409)
            .having((e) => e.code, 'code', 'APPOINTMENT_CONFLICT')
            .having((e) => e.message, 'message', contains('déjà un rendez-vous'))),
      );
    });

    test('400 de validation -> erreurs par champ', () {
      final e = ApiException.fromResponse(400, {
        'error': 'VALIDATION_ERROR',
        'message': 'Certains champs sont invalides.',
        'fieldErrors': [
          {'field': 'phone', 'message': 'Numéro de téléphone invalide.'},
        ],
      });
      expect(e.fieldErrors, {'phone': 'Numéro de téléphone invalide.'});
      expect(e.displayMessage, contains('Numéro de téléphone invalide.'));
    });
  });

  group('AuthInterceptor (JWT et refresh token)', () {
    test('ajoute le jeton Bearer aux requêtes', () async {
      final c = _client((_) => (200, {'ok': true}));
      await c.storage.saveTokens(accessToken: 'A1', refreshToken: 'R1');
      await c.dio.getJson('/auth/me');
      expect(c.adapter.requests.single.headers['Authorization'], 'Bearer A1');
    });

    test('token expiré : renouvellement puis rejeu transparent de la requête', () async {
      final c = _client((o) {
        if (o.path.endsWith('/auth/refresh')) {
          expect(o.data, {'refreshToken': 'R1'});
          return (200, {'accessToken': 'A2', 'refreshToken': 'R2'});
        }
        final auth = o.headers['Authorization'];
        return auth == 'Bearer A2' ? (200, {'id': 7}) : (401, {'error': 'TOKEN_EXPIRED', 'message': 'Session expirée'});
      });
      await c.storage.saveTokens(accessToken: 'A1', refreshToken: 'R1');

      final json = await c.dio.getJson('/auth/me');

      expect(json['id'], 7);
      expect(await c.storage.readAccessToken(), 'A2');
      expect(await c.storage.readRefreshToken(), 'R2');
      expect(c.adapter.requests.map((r) => r.path), ['/auth/me', '/auth/refresh', '/auth/me']);
      expect(c.expired, isEmpty);
    });

    test('refresh refusé (session révoquée) : jetons effacés et session expirée signalée', () async {
      final c = _client((o) => o.path.endsWith('/auth/refresh')
          ? (401, {'error': 'REFRESH_TOKEN_REUSED', 'message': 'Session révoquée'})
          : (401, {'error': 'TOKEN_EXPIRED', 'message': 'Session expirée'}));
      await c.storage.saveTokens(accessToken: 'A1', refreshToken: 'R1');

      await expectLater(c.dio.getJson('/patients'), throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 401)));
      expect(await c.storage.readAccessToken(), isNull);
      expect(c.expired, [1]);
    });

    test('compte désactivé : pas de refresh, session expirée signalée', () async {
      final c = _client((o) => (401, {'error': 'ACCOUNT_DISABLED', 'message': 'Compte désactivé'}));
      await c.storage.saveTokens(accessToken: 'A1', refreshToken: 'R1');
      await expectLater(c.dio.getJson('/patients'), throwsA(isA<ApiException>()));
      expect(c.adapter.requests.where((r) => r.path.endsWith('/auth/refresh')), isEmpty);
      expect(c.expired, [1]);
    });

    test('403 (accès interdit) : la session n\'est pas touchée', () async {
      final c = _client((o) => (403, {'error': 'FORBIDDEN', 'message': 'Accès refusé'}));
      await c.storage.saveTokens(accessToken: 'A1', refreshToken: 'R1');
      await expectLater(c.dio.getJson('/users'), throwsA(isA<ApiException>().having((e) => e.isForbidden, 'forbidden', true)));
      expect(await c.storage.readAccessToken(), 'A1');
      expect(c.expired, isEmpty);
    });
  });

  group('Repository (désérialisation JSON)', () {
    test('page de rendez-vous', () async {
      final dio = Dio(BaseOptions(baseUrl: 'http://test/api'))
        ..httpClientAdapter = FakeAdapter((o) {
          expect(o.queryParameters['from'], '2026-12-01');
          expect(o.queryParameters.containsKey('doctorId'), isFalse, reason: 'les filtres nuls ne sont pas envoyés');
          return (200, {
            'content': [
              {
                'id': 1, 'patientId': 2, 'patientName': 'Amine Patient-Démo', 'patientPhone': '0611111111',
                'doctorId': 3, 'doctorName': 'Dr Karim Alaoui (démo)', 'specialty': 'Médecine générale',
                'startAt': '2026-12-07T09:00:00', 'endAt': '2026-12-07T09:30:00', 'reason': 'Contrôle',
                'status': 'CONFIRMED', 'cancellationReason': null, 'createdAt': '2026-11-27T10:00:00.123456',
              },
            ],
            'page': 0, 'size': 50, 'totalElements': 1, 'totalPages': 1,
          });
        });
      final page = await AppointmentRepository(dio).search(from: DateTime(2026, 12, 1));
      expect(page.totalElements, 1);
      expect(page.isLast, isTrue);
      final a = page.content.single;
      expect(a.status, AppointmentStatus.confirmed);
      expect(a.startAt, DateTime(2026, 12, 7, 9));
      expect(a.endAt.difference(a.startAt), const Duration(minutes: 30));
    });
  });
}
