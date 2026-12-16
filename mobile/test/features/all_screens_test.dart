import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show FlutterError, FlutterErrorDetails, Size;
import 'package:medicabinet/app.dart';
import 'package:medicabinet/core/network/api_client.dart';
import 'package:medicabinet/core/router/app_router.dart';
import 'package:medicabinet/core/router/route_guard.dart';
import 'package:medicabinet/core/storage/token_storage.dart';
import 'package:medicabinet/features/auth/data/auth_models.dart';

import '../support/fake_adapter.dart';

/// Ouvre chaque écran de l'application, pour chaque rôle, avec des réponses réelles de l'API
/// enregistrées par `tool/capture_screen_fixtures.mjs` (backend de test, aucune donnée réelle).
/// Toute exception Flutter (débordement, contrainte négative, widget manquant...) fait échouer le test.
void main() {
  // screens.json : données variées pour les 4 rôles ; screens_empty.json : cabinet qui démarre (ADMIN seul, base vide).
  final fixtures = <String, dynamic>{
    ...jsonDecode(File('test/fixtures/screens.json').readAsStringSync()) as Map<String, dynamic>,
    for (final MapEntry(:key, :value)
        in (jsonDecode(File('test/fixtures/screens_empty.json').readAsStringSync()) as Map<String, dynamic>).entries)
      '$key (base vide)': value,
  };

  /// Écrans à ouvrir ; `{x}` est remplacé par l'identifiant enregistré pour le rôle.
  const routes = [
    '/home', '/appointments', '/patients', '/doctors', '/invoices', '/records', '/notifications', '/users',
    '/profile', '/more', '/settings', '/audit',
    '/appointments/new', '/appointments/{appointment}',
    '/patients/new', '/patients/{patient}', '/patients/{patient}/edit', '/patients/{patient}/record',
    '/doctors/new', '/doctors/{doctor}', '/doctors/{doctor}/edit', '/doctors/{doctor}/schedule',
    '/consultations/new?appointmentId={appointment}', '/consultations/{consultation}',
    '/prescriptions/new?consultationId={consultation}', '/prescriptions/{prescription}', '/prescriptions/{prescription}/edit',
    '/invoices/new?patientId={patient}', '/invoices/{invoice}',
    '/users/new', '/users/{user}/edit',
  ];
  const sizes = {'téléphone': Size(390, 844), 'navigateur': Size(1280, 800)};

  for (final MapEntry(key: roleName, value: data) in fixtures.entries) {
    final role = Role.values.firstWhere((r) => r.name.toUpperCase() == roleName.split(' ').first);
    final ids = (data['ids'] as Map<String, dynamic>);
    final responses = (data['responses'] as Map<String, dynamic>);

    for (final template in routes) {
      // Écran sans donnée enregistrée pour ce rôle (ex. aucune ordonnance visible par l'ADMIN) : ignoré.
      if (RegExp(r'\{(\w+)\}').allMatches(template).any((m) => ids[m[1]] == null)) continue;
      final route = template.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) => '${ids[m[1]]}');
      if (!RouteGuard.canAccess(role, Uri.parse(route).path)) continue;

      for (final MapEntry(key: sizeName, value: size) in sizes.entries) {
        testWidgets('$roleName $route ($sizeName)', (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          final missing = <String>{};
          final dio = Dio(BaseOptions(baseUrl: 'http://api.test/api'))
            ..httpClientAdapter = FakeAdapter((options) {
              if (options.method != 'GET') return (200, <String, dynamic>{});
              final reply = responses[options.path.split('?').first] as Map<String, dynamic>?;
              if (reply == null) {
                missing.add(options.path);
                return (404, {'error': 'NOT_FOUND', 'message': 'Réponse non enregistrée'});
              }
              return (reply['status'] as int, reply['body']);
            });
          final store = MemoryStore()
            ..values.addAll({'access_token': 'jeton', 'refresh_token': 'jeton', 'onboarding_seen': 'true'});
          final container = ProviderContainer(
            overrides: [
              tokenStorageProvider.overrideWithValue(TokenStorage(store)),
              onboardingSeenProvider.overrideWith(() => OnboardingSeen(true)),
              dioProvider.overrideWithValue(dio),
            ],
            retry: (_, _) => null,
          );
          addTearDown(container.dispose);

          // Erreurs Flutter collectées avec leur rapport complet (widget en cause, fichier:ligne).
          final errors = <FlutterErrorDetails>[];
          final previousOnError = FlutterError.onError;
          FlutterError.onError = errors.add;
          try {
            await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const MediCabinetApp()));
            await tester.pumpAndSettle();
            // L'accueil, affiché avant la navigation, a son propre test (/home).
            if (route != '/home') errors.clear();
            container.read(routerProvider).go(route);
            await tester.pumpAndSettle();
          } finally {
            FlutterError.onError = previousOnError;
          }

          expect(errors.map((e) => e.toString()).toList(), isEmpty);
          expect(find.textContaining('Page introuvable'), findsNothing);
          expect(missing, isEmpty, reason: 'Requêtes sans réponse enregistrée (relancer tool/capture_screen_fixtures.mjs)');
        });
      }
    }
  }
}
