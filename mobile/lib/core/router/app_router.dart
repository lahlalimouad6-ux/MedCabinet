import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/appointments/presentation/appointment_calendar_screen.dart';
import '../../features/appointments/presentation/appointment_detail_screen.dart';
import '../../features/appointments/presentation/appointment_form_screen.dart';
import '../../features/auth/application/auth_controller.dart';
import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/onboarding_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/consultations/presentation/consultation_screen.dart';
import '../../features/consultations/presentation/medical_record_screen.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/doctors/presentation/doctor_detail_screen.dart';
import '../../features/doctors/presentation/doctor_form_screen.dart';
import '../../features/doctors/presentation/doctor_list_screen.dart';
import '../../features/doctors/presentation/schedule_editor_screen.dart';
import '../../features/invoices/presentation/invoice_detail_screen.dart';
import '../../features/invoices/presentation/invoice_form_screen.dart';
import '../../features/invoices/presentation/invoice_list_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/patients/presentation/patient_detail_screen.dart';
import '../../features/patients/presentation/patient_form_screen.dart';
import '../../features/patients/presentation/patient_list_screen.dart';
import '../../features/prescriptions/presentation/prescription_detail_screen.dart';
import '../../features/prescriptions/presentation/prescription_form_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/shell/home_shell.dart';
import '../../features/shell/more_screen.dart';
import '../../features/users/presentation/user_form_screen.dart';
import '../../features/users/presentation/user_list_screen.dart';
import '../storage/token_storage.dart';
import 'route_guard.dart';

const publicRoutes = {'/onboarding', '/login', '/register', '/forgot-password', '/reset-password'};

/// Décision de redirection selon l'état de session (testée unitairement).
String? resolveRedirect({required AuthState auth, required bool onboardingSeen, required String path}) {
  switch (auth) {
    case AuthUnknown():
      return path == '/splash' ? null : '/splash';
    case AuthUnauthenticated():
      if (publicRoutes.contains(path)) return null;
      return onboardingSeen ? '/login' : '/onboarding';
    case AuthAuthenticated(:final user):
      if (publicRoutes.contains(path) || path == '/splash') return '/home';
      if (!RouteGuard.canAccess(user.role, path)) return '/home';
      return null;
  }
}

int _id(GoRouterState s, [String name = 'id']) => int.parse(s.pathParameters[name]!);
int? _query(GoRouterState s, String name) => int.tryParse(s.uri.queryParameters[name] ?? '');

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(authControllerProvider, (_, _) => refresh.value++);
  ref.listen(onboardingSeenProvider, (_, _) => refresh.value++);

  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) => resolveRedirect(
      auth: ref.read(authControllerProvider),
      onboardingSeen: ref.read(onboardingSeenProvider),
      path: state.uri.path,
    ),
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(path: '/forgot-password', builder: (_, _) => const ForgotPasswordScreen()),
      GoRoute(path: '/reset-password', builder: (_, s) => ResetPasswordScreen(initialToken: s.uri.queryParameters['token'])),

      // Onglets principaux (barre de navigation du rôle)
      ShellRoute(
        builder: (context, state, child) => HomeShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(path: '/home', builder: (_, _) => const DashboardScreen()),
          GoRoute(path: '/appointments', builder: (_, _) => const AppointmentCalendarScreen()),
          GoRoute(path: '/patients', builder: (_, _) => const PatientListScreen()),
          GoRoute(path: '/doctors', builder: (_, _) => const DoctorListScreen()),
          GoRoute(path: '/invoices', builder: (_, _) => const InvoiceListScreen()),
          GoRoute(path: '/records', builder: (_, _) => const MyRecordsScreen()),
          GoRoute(path: '/notifications', builder: (_, _) => const NotificationsScreen()),
          GoRoute(path: '/users', builder: (_, _) => const UserListScreen()),
          GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
          GoRoute(path: '/more', builder: (_, _) => const MoreScreen()),
        ],
      ),

      // Écrans de détail et formulaires (plein écran)
      GoRoute(
        path: '/appointments/new',
        builder: (_, s) => AppointmentFormScreen(
          rescheduleId: _query(s, 'reschedule'),
          initialPatientId: _query(s, 'patientId'),
          initialDoctorId: _query(s, 'doctorId'),
        ),
      ),
      GoRoute(path: '/appointments/:id', builder: (_, s) => AppointmentDetailScreen(appointmentId: _id(s))),
      GoRoute(path: '/patients/new', builder: (_, _) => const PatientFormScreen()),
      GoRoute(path: '/patients/:id', builder: (_, s) => PatientDetailScreen(patientId: _id(s))),
      GoRoute(path: '/patients/:id/edit', builder: (_, s) => PatientFormScreen(patientId: _id(s))),
      GoRoute(path: '/patients/:id/record', builder: (_, s) => MedicalRecordScreen(patientId: _id(s))),
      GoRoute(path: '/doctors/new', builder: (_, _) => const DoctorFormScreen()),
      GoRoute(path: '/doctors/:id', builder: (_, s) => DoctorDetailScreen(doctorId: _id(s))),
      GoRoute(path: '/doctors/:id/edit', builder: (_, s) => DoctorFormScreen(doctorId: _id(s))),
      GoRoute(path: '/doctors/:id/schedule', builder: (_, s) => ScheduleEditorScreen(doctorId: _id(s))),
      GoRoute(
        path: '/consultations/new',
        builder: (_, s) => ConsultationScreen(appointmentId: _query(s, 'appointmentId'), patientId: _query(s, 'patientId')),
      ),
      GoRoute(path: '/consultations/:id', builder: (_, s) => ConsultationScreen(consultationId: _id(s))),
      GoRoute(
        path: '/prescriptions/new',
        builder: (_, s) => PrescriptionFormScreen(consultationId: _query(s, 'consultationId')),
      ),
      GoRoute(path: '/prescriptions/:id', builder: (_, s) => PrescriptionDetailScreen(prescriptionId: _id(s))),
      GoRoute(path: '/prescriptions/:id/edit', builder: (_, s) => PrescriptionFormScreen(prescriptionId: _id(s))),
      GoRoute(
        path: '/invoices/new',
        builder: (_, s) => InvoiceFormScreen(consultationId: _query(s, 'consultationId'), patientId: _query(s, 'patientId')),
      ),
      GoRoute(path: '/invoices/:id', builder: (_, s) => InvoiceDetailScreen(invoiceId: _id(s))),
      GoRoute(path: '/users/new', builder: (_, _) => const UserFormScreen()),
      GoRoute(path: '/users/:id/edit', builder: (_, s) => UserFormScreen(userId: _id(s))),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
      GoRoute(path: '/audit', builder: (_, _) => const AuditScreen()),
    ],
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(),
      body: Center(child: Text('Page introuvable : ${state.uri.path}')),
    ),
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});
