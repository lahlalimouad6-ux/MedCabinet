import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/json.dart';

enum PrescriptionStatus {
  draft('DRAFT', 'Brouillon', AppColors.warning),
  issued('ISSUED', 'Émise', AppColors.accent),
  cancelled('CANCELLED', 'Annulée', AppColors.danger);

  const PrescriptionStatus(this.api, this.label, this.color);

  final String api;
  final String label;
  final Color color;

  static PrescriptionStatus fromApi(String value) => PrescriptionStatus.values.firstWhere((s) => s.api == value);
}

class PrescriptionSummary {
  const PrescriptionSummary({
    required this.id,
    required this.number,
    required this.patientId,
    required this.patientName,
    required this.doctorId,
    required this.doctorName,
    required this.prescriptionDate,
    required this.status,
  });

  final int id;
  final String number;
  final int patientId;
  final String patientName;
  final int doctorId;
  final String doctorName;
  final DateTime prescriptionDate;
  final PrescriptionStatus status;

  factory PrescriptionSummary.fromJson(Json json) => PrescriptionSummary(
        id: json['id'] as int,
        number: json['number'] as String,
        patientId: json['patientId'] as int,
        patientName: json['patientName'] as String,
        doctorId: json['doctorId'] as int,
        doctorName: json['doctorName'] as String,
        prescriptionDate: parseDateRequired(json['prescriptionDate']),
        status: PrescriptionStatus.fromApi(json['status'] as String),
      );
}

class PrescriptionItem {
  const PrescriptionItem({
    required this.medicationName,
    required this.dosage,
    required this.frequency,
    required this.duration,
    this.instructions,
  });

  final String medicationName;
  final String dosage;
  final String frequency;
  final String duration;
  final String? instructions;

  factory PrescriptionItem.fromJson(Json json) => PrescriptionItem(
        medicationName: json['medicationName'] as String,
        dosage: json['dosage'] as String,
        frequency: json['frequency'] as String,
        duration: json['duration'] as String,
        instructions: json['instructions'] as String?,
      );

  Json toJson() => {
        'medicationName': medicationName,
        'dosage': dosage,
        'frequency': frequency,
        'duration': duration,
        'instructions': instructions,
      };
}

class Prescription {
  const Prescription({
    required this.id,
    required this.number,
    required this.status,
    required this.prescriptionDate,
    this.issuedAt,
    required this.consultationId,
    this.diagnosis,
    required this.patientId,
    required this.patientName,
    required this.patientBirthDate,
    required this.doctorId,
    required this.doctorName,
    required this.doctorSpecialty,
    required this.doctorLicenseNumber,
    this.recommendations,
    required this.items,
    required this.legalNotice,
  });

  final int id;
  final String number;
  final PrescriptionStatus status;
  final DateTime prescriptionDate;
  final DateTime? issuedAt;
  final int consultationId;
  final String? diagnosis;
  final int patientId;
  final String patientName;
  final DateTime patientBirthDate;
  final int doctorId;
  final String doctorName;
  final String doctorSpecialty;
  final String doctorLicenseNumber;
  final String? recommendations;
  final List<PrescriptionItem> items;
  final String legalNotice;

  factory Prescription.fromJson(Json json) => Prescription(
        id: json['id'] as int,
        number: json['number'] as String,
        status: PrescriptionStatus.fromApi(json['status'] as String),
        prescriptionDate: parseDateRequired(json['prescriptionDate']),
        issuedAt: parseDate(json['issuedAt']),
        consultationId: json['consultationId'] as int,
        diagnosis: json['diagnosis'] as String?,
        patientId: json['patientId'] as int,
        patientName: json['patientName'] as String,
        patientBirthDate: parseDateRequired(json['patientBirthDate']),
        doctorId: json['doctorId'] as int,
        doctorName: json['doctorName'] as String,
        doctorSpecialty: json['doctorSpecialty'] as String,
        doctorLicenseNumber: json['doctorLicenseNumber'] as String,
        recommendations: json['recommendations'] as String?,
        items: parseList(json['items'], PrescriptionItem.fromJson),
        legalNotice: json['legalNotice'] as String,
      );
}
