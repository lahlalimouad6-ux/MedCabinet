import '../../../core/utils/json.dart';

const weekDays = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'];

/// Heure "HH:mm" (le backend envoie "09:00:00" ou "09:00").
class TimeOfDayValue implements Comparable<TimeOfDayValue> {
  const TimeOfDayValue(this.hour, this.minute);

  final int hour;
  final int minute;

  factory TimeOfDayValue.parse(String value) {
    final parts = value.split(':');
    return TimeOfDayValue(int.parse(parts[0]), int.parse(parts[1]));
  }

  int get minutes => hour * 60 + minute;

  String get label => '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  @override
  int compareTo(TimeOfDayValue other) => minutes.compareTo(other.minutes);

  @override
  String toString() => label;
}

class ScheduleItem {
  const ScheduleItem({required this.dayOfWeek, required this.startTime, required this.endTime});

  /// 1 = lundi ... 7 = dimanche.
  final int dayOfWeek;
  final TimeOfDayValue startTime;
  final TimeOfDayValue endTime;

  String get dayLabel => weekDays[dayOfWeek - 1];

  factory ScheduleItem.fromJson(Json json) => ScheduleItem(
        dayOfWeek: json['dayOfWeek'] as int,
        startTime: TimeOfDayValue.parse(json['startTime'] as String),
        endTime: TimeOfDayValue.parse(json['endTime'] as String),
      );

  Json toJson() => {'dayOfWeek': dayOfWeek, 'startTime': startTime.label, 'endTime': endTime.label};
}

class Doctor {
  const Doctor({
    required this.id,
    required this.userId,
    required this.firstName,
    required this.lastName,
    required this.fullName,
    required this.email,
    this.phone,
    required this.specialty,
    required this.licenseNumber,
    required this.consultationDurationMin,
    required this.consultationFee,
    required this.active,
    this.schedules,
  });

  final int id;
  final int userId;
  final String firstName;
  final String lastName;
  final String fullName;
  final String email;
  final String? phone;
  final String specialty;
  final String licenseNumber;
  final int consultationDurationMin;
  final double consultationFee;
  final bool active;
  final List<ScheduleItem>? schedules;

  factory Doctor.fromJson(Json json) => Doctor(
        id: json['id'] as int,
        userId: json['userId'] as int,
        firstName: json['firstName'] as String,
        lastName: json['lastName'] as String,
        fullName: json['fullName'] as String,
        email: json['email'] as String,
        phone: json['phone'] as String?,
        specialty: json['specialty'] as String,
        licenseNumber: json['licenseNumber'] as String,
        consultationDurationMin: json['consultationDurationMin'] as int,
        consultationFee: toDouble(json['consultationFee']),
        active: json['active'] as bool,
        schedules: json['schedules'] == null ? null : parseList(json['schedules'], ScheduleItem.fromJson),
      );
}

class DoctorInput {
  const DoctorInput({
    required this.email,
    this.password,
    required this.firstName,
    required this.lastName,
    required this.phone,
    required this.specialty,
    required this.licenseNumber,
    required this.consultationDurationMin,
    required this.consultationFee,
    this.active = true,
  });

  final String email;
  final String? password;
  final String firstName;
  final String lastName;
  final String phone;
  final String specialty;
  final String licenseNumber;
  final int consultationDurationMin;
  final double consultationFee;
  final bool active;

  Json toJson() => compact({
        'email': email,
        'password': password,
        'firstName': firstName,
        'lastName': lastName,
        'phone': phone,
        'specialty': specialty,
        'licenseNumber': licenseNumber,
        'consultationDurationMin': consultationDurationMin,
        'consultationFee': consultationFee,
        'active': active,
      });
}

class Unavailability {
  const Unavailability({required this.id, required this.startAt, required this.endAt, this.reason});

  final int id;
  final DateTime startAt;
  final DateTime endAt;
  final String? reason;

  factory Unavailability.fromJson(Json json) => Unavailability(
        id: json['id'] as int,
        startAt: parseDateRequired(json['startAt']),
        endAt: parseDateRequired(json['endAt']),
        reason: json['reason'] as String?,
      );
}

class TimeSlot {
  const TimeSlot({required this.startAt, required this.endAt});

  final DateTime startAt;
  final DateTime endAt;

  factory TimeSlot.fromJson(Json json) =>
      TimeSlot(startAt: parseDateRequired(json['startAt']), endAt: parseDateRequired(json['endAt']));
}

class DoctorStats {
  const DoctorStats({
    required this.appointmentsToday,
    required this.upcomingAppointments,
    required this.patientsCount,
    required this.consultationsTotal,
    required this.consultationsThisMonth,
    required this.revenueThisMonth,
  });

  final int appointmentsToday;
  final int upcomingAppointments;
  final int patientsCount;
  final int consultationsTotal;
  final int consultationsThisMonth;
  final double revenueThisMonth;

  factory DoctorStats.fromJson(Json json) => DoctorStats(
        appointmentsToday: json['appointmentsToday'] as int,
        upcomingAppointments: json['upcomingAppointments'] as int,
        patientsCount: json['patientsCount'] as int,
        consultationsTotal: json['consultationsTotal'] as int,
        consultationsThisMonth: json['consultationsThisMonth'] as int,
        revenueThisMonth: toDouble(json['revenueThisMonth']),
      );
}
