import '../../../core/utils/json.dart';
import '../../auth/data/auth_models.dart';

/// Compte utilisateur vu par l'administrateur (GET /users).
class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.role,
    required this.firstName,
    required this.lastName,
    this.phone,
    required this.enabled,
    this.lastLoginAt,
  });

  final int id;
  final String email;
  final Role role;
  final String firstName;
  final String lastName;
  final String? phone;
  final bool enabled;
  final DateTime? lastLoginAt;

  String get fullName => '$firstName $lastName';

  factory AppUser.fromJson(Json json) => AppUser(
        id: json['id'] as int,
        email: json['email'] as String,
        role: Role.fromApi(json['role'] as String),
        firstName: json['firstName'] as String,
        lastName: json['lastName'] as String,
        phone: json['phone'] as String?,
        enabled: json['enabled'] as bool,
        lastLoginAt: parseDate(json['lastLoginAt']),
      );
}
