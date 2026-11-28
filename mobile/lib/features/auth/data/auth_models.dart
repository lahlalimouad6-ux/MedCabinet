import '../../../core/utils/json.dart';

enum Role {
  admin('ADMIN', 'Administrateur'),
  doctor('DOCTOR', 'Médecin'),
  secretary('SECRETARY', 'Secrétaire'),
  patient('PATIENT', 'Patient');

  const Role(this.api, this.label);

  final String api;
  final String label;

  static Role fromApi(String value) => Role.values.firstWhere((r) => r.api == value);
}

/// Utilisateur connecté (GET /auth/me).
class SessionUser {
  const SessionUser({
    required this.id,
    required this.email,
    required this.role,
    required this.firstName,
    required this.lastName,
    this.phone,
    this.doctorId,
    this.patientId,
    this.lastLoginAt,
  });

  final int id;
  final String email;
  final Role role;
  final String firstName;
  final String lastName;
  final String? phone;
  final int? doctorId;
  final int? patientId;
  final DateTime? lastLoginAt;

  String get fullName => role == Role.doctor ? 'Dr $firstName $lastName' : '$firstName $lastName';

  bool get isAdmin => role == Role.admin;
  bool get isDoctor => role == Role.doctor;
  bool get isSecretary => role == Role.secretary;
  bool get isPatient => role == Role.patient;

  /// Accueil du cabinet : gestion administrative (patients, rendez-vous, factures).
  bool get isFrontDesk => isAdmin || isSecretary;

  factory SessionUser.fromJson(Json json) => SessionUser(
        id: json['id'] as int,
        email: json['email'] as String,
        role: Role.fromApi(json['role'] as String),
        firstName: json['firstName'] as String,
        lastName: json['lastName'] as String,
        phone: json['phone'] as String?,
        doctorId: toIntOrNull(json['doctorId']),
        patientId: toIntOrNull(json['patientId']),
        lastLoginAt: parseDate(json['lastLoginAt']),
      );
}

class AuthResult {
  const AuthResult({required this.accessToken, required this.refreshToken, required this.user});

  final String accessToken;
  final String refreshToken;
  final SessionUser user;

  factory AuthResult.fromJson(Json json) => AuthResult(
        accessToken: json['accessToken'] as String,
        refreshToken: json['refreshToken'] as String,
        user: SessionUser.fromJson(json['user'] as Json),
      );
}

class RegisterData {
  const RegisterData({
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.password,
    required this.phone,
    required this.birthDate,
    required this.gender,
  });

  final String firstName;
  final String lastName;
  final String email;
  final String password;
  final String phone;
  final DateTime birthDate;
  final String gender;
}
