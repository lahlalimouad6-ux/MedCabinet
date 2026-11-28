import 'package:flutter_test/flutter_test.dart';
import 'package:medicabinet/core/router/app_router.dart';
import 'package:medicabinet/core/router/route_guard.dart';
import 'package:medicabinet/features/auth/application/auth_controller.dart';
import 'package:medicabinet/features/auth/data/auth_models.dart';
import 'package:medicabinet/features/shell/home_shell.dart';

SessionUser _user(Role role) => SessionUser(id: 1, email: 'x@test.ma', role: role, firstName: 'Test', lastName: 'User');

void main() {
  group('Redirections du routeur', () {
    test('session en cours de vérification -> splash', () {
      expect(resolveRedirect(auth: const AuthUnknown(), onboardingSeen: true, path: '/home'), '/splash');
      expect(resolveRedirect(auth: const AuthUnknown(), onboardingSeen: true, path: '/splash'), isNull);
    });

    test('non connecté -> onboarding la première fois, puis connexion', () {
      expect(resolveRedirect(auth: const AuthUnauthenticated(), onboardingSeen: false, path: '/home'), '/onboarding');
      expect(resolveRedirect(auth: const AuthUnauthenticated(), onboardingSeen: true, path: '/patients/3'), '/login');
      expect(resolveRedirect(auth: const AuthUnauthenticated(), onboardingSeen: true, path: '/register'), isNull);
    });

    test('connecté -> les écrans publics renvoient vers l\'accueil', () {
      final auth = AuthAuthenticated(_user(Role.patient));
      expect(resolveRedirect(auth: auth, onboardingSeen: true, path: '/login'), '/home');
      expect(resolveRedirect(auth: auth, onboardingSeen: true, path: '/splash'), '/home');
      expect(resolveRedirect(auth: auth, onboardingSeen: true, path: '/appointments/5'), isNull);
    });

    test('écran non autorisé pour le rôle -> accueil', () {
      final patient = AuthAuthenticated(_user(Role.patient));
      expect(resolveRedirect(auth: patient, onboardingSeen: true, path: '/users'), '/home');
      expect(resolveRedirect(auth: patient, onboardingSeen: true, path: '/patients'), '/home');
      final secretary = AuthAuthenticated(_user(Role.secretary));
      expect(resolveRedirect(auth: secretary, onboardingSeen: true, path: '/consultations/4'), '/home');
    });
  });

  group('RouteGuard', () {
    test('ADMIN : comptes et audit, jamais le dossier médical', () {
      expect(RouteGuard.canAccess(Role.admin, '/users'), isTrue);
      expect(RouteGuard.canAccess(Role.admin, '/audit'), isTrue);
      expect(RouteGuard.canAccess(Role.admin, '/patients/2/record'), isFalse);
      expect(RouteGuard.canAccess(Role.admin, '/consultations/1'), isFalse);
    });

    test('DOCTOR : consultations et ordonnances, pas la facturation', () {
      expect(RouteGuard.canAccess(Role.doctor, '/consultations/new'), isTrue);
      expect(RouteGuard.canAccess(Role.doctor, '/prescriptions/new'), isTrue);
      expect(RouteGuard.canAccess(Role.doctor, '/invoices/new'), isFalse);
      expect(RouteGuard.canAccess(Role.doctor, '/doctors/3/schedule'), isTrue);
    });

    test('SECRETARY : patients et factures, pas les données médicales', () {
      expect(RouteGuard.canAccess(Role.secretary, '/patients/new'), isTrue);
      expect(RouteGuard.canAccess(Role.secretary, '/invoices/new'), isTrue);
      expect(RouteGuard.canAccess(Role.secretary, '/patients/2/record'), isFalse);
      expect(RouteGuard.canAccess(Role.secretary, '/prescriptions/9'), isFalse);
    });

    test('PATIENT : son dossier, ses ordonnances, pas la liste des patients', () {
      expect(RouteGuard.canAccess(Role.patient, '/records'), isTrue);
      expect(RouteGuard.canAccess(Role.patient, '/prescriptions/9'), isTrue);
      expect(RouteGuard.canAccess(Role.patient, '/patients'), isFalse);
      expect(RouteGuard.canAccess(Role.patient, '/appointments/new'), isTrue);
    });
  });

  test('barre de navigation : 5 onglets différents par rôle', () {
    for (final role in Role.values) {
      final tabs = tabsFor(role);
      expect(tabs, hasLength(5));
      expect(tabs.first.path, '/home');
      for (final t in tabs) {
        expect(RouteGuard.canAccess(role, t.path), isTrue, reason: '${role.name} -> ${t.path}');
      }
    }
    expect(tabsFor(Role.admin).map((t) => t.path), contains('/users'));
    expect(tabsFor(Role.patient).map((t) => t.path), contains('/records'));
  });
}
