import '../../features/auth/data/auth_models.dart';

/// Contrôle d'accès des écrans selon le rôle.
///
/// C'est un confort d'interface uniquement : masquer un écran ne protège rien.
/// Le backend vérifie chaque requête (rôle et propriété de la donnée).
class RouteGuard {
  const RouteGuard._();

  static final _rules = <(RegExp, Set<Role>)>[
    (RegExp(r'^/users'), {Role.admin}),
    (RegExp(r'^/audit'), {Role.admin}),
    (RegExp(r'^/more'), {Role.admin}),
    (RegExp(r'^/doctors/new$'), {Role.admin}),
    (RegExp(r'^/doctors/\d+/edit$'), {Role.admin}),
    (RegExp(r'^/doctors/\d+/schedule$'), {Role.admin, Role.doctor}),
    (RegExp(r'^/patients$'), {Role.admin, Role.secretary, Role.doctor}),
    (RegExp(r'^/patients/new$'), {Role.admin, Role.secretary}),
    (RegExp(r'^/patients/\d+/edit$'), {Role.admin, Role.secretary, Role.patient}),
    (RegExp(r'^/patients/\d+/record$'), {Role.doctor, Role.patient}),
    (RegExp(r'^/records$'), {Role.patient}),
    (RegExp(r'^/consultations/new$'), {Role.doctor}),
    (RegExp(r'^/consultations'), {Role.doctor, Role.patient}),
    (RegExp(r'^/prescriptions/new$'), {Role.doctor}),
    (RegExp(r'^/prescriptions/\d+/edit$'), {Role.doctor}),
    (RegExp(r'^/prescriptions'), {Role.doctor, Role.patient}),
    (RegExp(r'^/invoices/new$'), {Role.admin, Role.secretary}),
  ];

  static bool canAccess(Role role, String path) {
    for (final (pattern, roles) in _rules) {
      if (pattern.hasMatch(path)) return roles.contains(role);
    }
    return true;
  }
}
