import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/json.dart';

enum AppointmentStatus {
  pending('PENDING', 'En attente', AppColors.warning),
  confirmed('CONFIRMED', 'Confirmé', AppColors.primary),
  cancelled('CANCELLED', 'Annulé', AppColors.danger),
  completed('COMPLETED', 'Terminé', AppColors.accent),
  noShow('NO_SHOW', 'Absent', AppColors.neutral);

  const AppointmentStatus(this.api, this.label, this.color);

  final String api;
  final String label;
  final Color color;

  bool get isActive => this == pending || this == confirmed;

  static AppointmentStatus fromApi(String value) => AppointmentStatus.values.firstWhere((s) => s.api == value);
}

class Appointment {
  const Appointment({
    required this.id,
    required this.patientId,
    required this.patientName,
    this.patientPhone,
    required this.doctorId,
    required this.doctorName,
    required this.specialty,
    required this.startAt,
    required this.endAt,
    required this.reason,
    required this.status,
    this.cancellationReason,
    this.createdAt,
    this.consultationId,
  });

  final int id;
  final int patientId;
  final String patientName;
  final String? patientPhone;
  final int doctorId;
  final String doctorName;
  final String specialty;
  final DateTime startAt;
  final DateTime endAt;
  final String reason;
  final AppointmentStatus status;
  final String? cancellationReason;
  final DateTime? createdAt;

  /// Renseigné uniquement dans le détail (GET /appointments/{id}).
  final int? consultationId;

  factory Appointment.fromJson(Json json) => Appointment(
        id: json['id'] as int,
        patientId: json['patientId'] as int,
        patientName: json['patientName'] as String,
        patientPhone: json['patientPhone'] as String?,
        doctorId: json['doctorId'] as int,
        doctorName: json['doctorName'] as String,
        specialty: json['specialty'] as String,
        startAt: parseDateRequired(json['startAt']),
        endAt: parseDateRequired(json['endAt']),
        reason: json['reason'] as String,
        status: AppointmentStatus.fromApi(json['status'] as String),
        cancellationReason: json['cancellationReason'] as String?,
        createdAt: parseDate(json['createdAt']),
        consultationId: toIntOrNull(json['consultationId']),
      );
}
