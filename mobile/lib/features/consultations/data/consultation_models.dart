import '../../../core/utils/json.dart';

enum ConsultationStatus {
  inProgress('IN_PROGRESS', 'En cours'),
  completed('COMPLETED', 'Clôturée');

  const ConsultationStatus(this.api, this.label);

  final String api;
  final String label;

  static ConsultationStatus fromApi(String value) => ConsultationStatus.values.firstWhere((s) => s.api == value);
}

class Consultation {
  const Consultation({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.doctorId,
    required this.doctorName,
    required this.specialty,
    this.appointmentId,
    required this.consultationDate,
    required this.reason,
    this.symptoms,
    this.diagnosis,
    this.observations,
    this.recommendedTreatment,
    this.privateNotes,
    required this.status,
    this.completedAt,
    this.updatedAt,
  });

  final int id;
  final int patientId;
  final String patientName;
  final int doctorId;
  final String doctorName;
  final String specialty;
  final int? appointmentId;
  final DateTime consultationDate;
  final String reason;
  final String? symptoms;
  final String? diagnosis;
  final String? observations;
  final String? recommendedTreatment;

  /// Toujours null pour un patient ou un confrère (filtré par le backend).
  final String? privateNotes;
  final ConsultationStatus status;
  final DateTime? completedAt;
  final DateTime? updatedAt;

  bool get isCompleted => status == ConsultationStatus.completed;

  factory Consultation.fromJson(Json json) => Consultation(
        id: json['id'] as int,
        patientId: json['patientId'] as int,
        patientName: json['patientName'] as String,
        doctorId: json['doctorId'] as int,
        doctorName: json['doctorName'] as String,
        specialty: json['specialty'] as String,
        appointmentId: toIntOrNull(json['appointmentId']),
        consultationDate: parseDateRequired(json['consultationDate']),
        reason: json['reason'] as String,
        symptoms: json['symptoms'] as String?,
        diagnosis: json['diagnosis'] as String?,
        observations: json['observations'] as String?,
        recommendedTreatment: json['recommendedTreatment'] as String?,
        privateNotes: json['privateNotes'] as String?,
        status: ConsultationStatus.fromApi(json['status'] as String),
        completedAt: parseDate(json['completedAt']),
        updatedAt: parseDate(json['updatedAt']),
      );
}

class ConsultationInput {
  const ConsultationInput({
    required this.reason,
    this.symptoms,
    this.diagnosis,
    this.observations,
    this.recommendedTreatment,
    this.privateNotes,
  });

  final String reason;
  final String? symptoms;
  final String? diagnosis;
  final String? observations;
  final String? recommendedTreatment;
  final String? privateNotes;

  Json toJson() => {
        'reason': reason,
        'symptoms': symptoms,
        'diagnosis': diagnosis,
        'observations': observations,
        'recommendedTreatment': recommendedTreatment,
        'privateNotes': privateNotes,
      };
}
