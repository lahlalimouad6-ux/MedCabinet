import '../../../core/utils/json.dart';
import '../../appointments/data/appointment_models.dart';
import '../../consultations/data/consultation_models.dart';
import '../../prescriptions/data/prescription_models.dart';

class MonthlyPoint {
  const MonthlyPoint({required this.month, required this.appointments, required this.consultations, required this.revenue});

  final int month;
  final int appointments;
  final int consultations;
  final double revenue;

  factory MonthlyPoint.fromJson(Json json) => MonthlyPoint(
        month: json['month'] as int,
        appointments: json['appointments'] as int,
        consultations: json['consultations'] as int,
        revenue: toDouble(json['revenue']),
      );
}

class AdminDashboard {
  const AdminDashboard({
    required this.totalPatients,
    required this.totalDoctors,
    required this.totalSecretaries,
    required this.appointmentsToday,
    required this.pendingAppointments,
    required this.consultationsThisMonth,
    required this.revenueThisMonth,
    required this.revenueThisYear,
    required this.unpaidInvoices,
    required this.unpaidAmount,
    required this.monthly,
  });

  final int totalPatients;
  final int totalDoctors;
  final int totalSecretaries;
  final int appointmentsToday;
  final int pendingAppointments;
  final int consultationsThisMonth;
  final double revenueThisMonth;
  final double revenueThisYear;
  final int unpaidInvoices;
  final double unpaidAmount;
  final List<MonthlyPoint> monthly;

  factory AdminDashboard.fromJson(Json json) => AdminDashboard(
        totalPatients: json['totalPatients'] as int,
        totalDoctors: json['totalDoctors'] as int,
        totalSecretaries: json['totalSecretaries'] as int,
        appointmentsToday: json['appointmentsToday'] as int,
        pendingAppointments: json['pendingAppointments'] as int,
        consultationsThisMonth: json['consultationsThisMonth'] as int,
        revenueThisMonth: toDouble(json['revenueThisMonth']),
        revenueThisYear: toDouble(json['revenueThisYear']),
        unpaidInvoices: json['unpaidInvoices'] as int,
        unpaidAmount: toDouble(json['unpaidAmount']),
        monthly: parseList(json['monthly'], MonthlyPoint.fromJson),
      );
}

class DoctorDashboard {
  const DoctorDashboard({
    required this.appointmentsToday,
    required this.patientsCount,
    required this.consultationsThisMonth,
    required this.consultationsTotal,
    required this.todaySchedule,
    required this.recentConsultations,
    required this.monthly,
  });

  final int appointmentsToday;
  final int patientsCount;
  final int consultationsThisMonth;
  final int consultationsTotal;
  final List<Appointment> todaySchedule;
  final List<Consultation> recentConsultations;
  final List<MonthlyPoint> monthly;

  factory DoctorDashboard.fromJson(Json json) => DoctorDashboard(
        appointmentsToday: json['appointmentsToday'] as int,
        patientsCount: json['patientsCount'] as int,
        consultationsThisMonth: json['consultationsThisMonth'] as int,
        consultationsTotal: json['consultationsTotal'] as int,
        todaySchedule: parseList(json['todaySchedule'], Appointment.fromJson),
        recentConsultations: parseList(json['recentConsultations'], Consultation.fromJson),
        monthly: parseList(json['monthly'], MonthlyPoint.fromJson),
      );
}

class SecretaryDashboard {
  const SecretaryDashboard({
    required this.appointmentsToday,
    required this.pendingAppointments,
    required this.newPatientsThisMonth,
    required this.unpaidInvoices,
    required this.unpaidAmount,
    required this.todayAppointments,
  });

  final int appointmentsToday;
  final int pendingAppointments;
  final int newPatientsThisMonth;
  final int unpaidInvoices;
  final double unpaidAmount;
  final List<Appointment> todayAppointments;

  factory SecretaryDashboard.fromJson(Json json) => SecretaryDashboard(
        appointmentsToday: json['appointmentsToday'] as int,
        pendingAppointments: json['pendingAppointments'] as int,
        newPatientsThisMonth: json['newPatientsThisMonth'] as int,
        unpaidInvoices: json['unpaidInvoices'] as int,
        unpaidAmount: toDouble(json['unpaidAmount']),
        todayAppointments: parseList(json['todayAppointments'], Appointment.fromJson),
      );
}

class PatientDashboard {
  const PatientDashboard({
    this.nextAppointment,
    required this.totalAppointments,
    required this.latestPrescriptions,
    required this.totalInvoices,
    required this.unpaidInvoices,
    required this.unpaidAmount,
  });

  final Appointment? nextAppointment;
  final int totalAppointments;
  final List<PrescriptionSummary> latestPrescriptions;
  final int totalInvoices;
  final int unpaidInvoices;
  final double unpaidAmount;

  factory PatientDashboard.fromJson(Json json) => PatientDashboard(
        nextAppointment: json['nextAppointment'] == null ? null : Appointment.fromJson(json['nextAppointment'] as Json),
        totalAppointments: json['totalAppointments'] as int,
        latestPrescriptions: parseList(json['latestPrescriptions'], PrescriptionSummary.fromJson),
        totalInvoices: json['totalInvoices'] as int,
        unpaidInvoices: json['unpaidInvoices'] as int,
        unpaidAmount: toDouble(json['unpaidAmount']),
      );
}

class ClinicSettings {
  const ClinicSettings({
    required this.clinicName,
    this.address,
    this.phone,
    this.email,
    required this.patientCancelMinHours,
    required this.defaultConsultationFee,
  });

  final String clinicName;
  final String? address;
  final String? phone;
  final String? email;
  final int patientCancelMinHours;
  final double defaultConsultationFee;

  factory ClinicSettings.fromJson(Json json) => ClinicSettings(
        clinicName: json['clinicName'] as String,
        address: json['address'] as String?,
        phone: json['phone'] as String?,
        email: json['email'] as String?,
        patientCancelMinHours: json['patientCancelMinHours'] as int,
        defaultConsultationFee: toDouble(json['defaultConsultationFee']),
      );

  Json toJson() => {
        'clinicName': clinicName,
        'address': address,
        'phone': phone,
        'email': email,
        'patientCancelMinHours': patientCancelMinHours,
        'defaultConsultationFee': defaultConsultationFee,
      };
}

class AuditEntry {
  const AuditEntry({
    required this.id,
    required this.actorName,
    this.actorRole,
    required this.action,
    required this.entityType,
    this.entityId,
    this.details,
    required this.createdAt,
  });

  final int id;
  final String actorName;
  final String? actorRole;
  final String action;
  final String entityType;
  final int? entityId;
  final String? details;
  final DateTime createdAt;

  factory AuditEntry.fromJson(Json json) => AuditEntry(
        id: json['id'] as int,
        actorName: json['actorName'] as String,
        actorRole: json['actorRole'] as String?,
        action: json['action'] as String,
        entityType: json['entityType'] as String,
        entityId: toIntOrNull(json['entityId']),
        details: json['details'] as String?,
        createdAt: parseDateRequired(json['createdAt']),
      );
}
