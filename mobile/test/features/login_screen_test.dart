import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:medicabinet/app.dart';
import 'package:medicabinet/core/network/api_exception.dart';
import 'package:medicabinet/core/storage/token_storage.dart';
import 'package:medicabinet/features/auth/data/auth_models.dart';
import 'package:medicabinet/features/auth/data/auth_repository.dart';
import 'package:medicabinet/features/auth/presentation/login_screen.dart';
import 'package:medicabinet/features/auth/presentation/onboarding_screen.dart';

/// Faux dépôt : refuse tout identifiant sauf le compte de test.
class _FakeAuthRepository implements AuthRepository {
  int loginCalls = 0;

  @override
  Future<AuthResult> login(String email, String password) async {
    loginCalls++;
    throw const ApiException(statusCode: 401, code: 'INVALID_CREDENTIALS', message: 'Email ou mot de passe incorrect.');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

Future<_FakeAuthRepository> _pumpApp(WidgetTester tester, {required bool onboardingSeen}) async {
  final repo = _FakeAuthRepository();
  final store = MemoryStore();
  if (onboardingSeen) store.values['onboarding_seen'] = 'true';
  await tester.pumpWidget(ProviderScope(
    overrides: [
      tokenStorageProvider.overrideWithValue(TokenStorage(store)),
      onboardingSeenProvider.overrideWith(() => OnboardingSeen(onboardingSeen)),
      authRepositoryProvider.overrideWithValue(repo),
    ],
    retry: (_, _) => null,
    child: const MediCabinetApp(),
  ));
  await tester.pumpAndSettle();
  return repo;
}

void main() {
  testWidgets('Navigation : premier lancement sans session -> onboarding', (tester) async {
    await _pumpApp(tester, onboardingSeen: false);
    expect(find.byType(OnboardingScreen), findsOneWidget);

    await tester.tap(find.text('Passer'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('Navigation : sans session -> écran de connexion, lien vers l\'inscription', (tester) async {
    await _pumpApp(tester, onboardingSeen: true);
    expect(find.byType(LoginScreen), findsOneWidget);

    await tester.tap(find.text('Créer un compte'));
    await tester.pumpAndSettle();
    expect(find.text('Créer un compte patient'), findsOneWidget);
  });

  testWidgets('Formulaire de connexion : champs obligatoires et format email validés avant envoi', (tester) async {
    final repo = await _pumpApp(tester, onboardingSeen: true);

    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pump();
    expect(find.text("L'email est obligatoire."), findsOneWidget);
    expect(find.text('Le mot de passe est obligatoire.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('login-email')), 'pas-un-email');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pump();
    expect(find.text('Adresse email invalide.'), findsOneWidget);
    expect(repo.loginCalls, 0, reason: 'aucune requête tant que le formulaire est invalide');
  });

  testWidgets('Connexion invalide : le message du serveur est affiché', (tester) async {
    final repo = await _pumpApp(tester, onboardingSeen: true);

    await tester.enterText(find.byKey(const Key('login-email')), 'inconnu@test.ma');
    await tester.enterText(find.byKey(const Key('login-password')), 'Mauvais123');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();

    expect(repo.loginCalls, 1);
    expect(find.byKey(const Key('login-error')), findsOneWidget);
    expect(find.text('Email ou mot de passe incorrect.'), findsOneWidget);
    expect(find.byType(LoginScreen), findsOneWidget);
  });
}
