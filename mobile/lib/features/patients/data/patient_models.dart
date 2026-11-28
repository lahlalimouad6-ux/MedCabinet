import '../../../core/utils/json.dart';

enum Gender {
  male('MALE', 'Homme'),
  female('FEMALE', 'Femme');

  const Gender(this.api, this.label);

  final String api;
  final String label;

  static Gender fromApi(String value) => Gender.values.firstWhere((g) => g.api == value);
}

const bloodGroups = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

class Patient {
  const Patient({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.fullName,
    required this.birthDate,
    required this.age,
    required this.gender,
    required this.phone,
    this.email,
    this.address,
    this.bloodGroup,
    this.emergencyContactName,
    this.emergencyContactPhone,
    required this.archived,
    required this.hasAccount,
    this.createdAt,
  });

  final int id;
  final String firstName;
  final String lastName;
  final String fullName;
  final DateTime birthDate;
  final int age;
  final Gender gender;
  final String phone;
  final String? email;
  final String? address;
  final String? bloodGroup;
  final String? emergencyContactName;
  final String? emergencyContactPhone;
  final bool archived;
  final bool hasAccount;
  final DateTime? createdAt;

  factory Patient.fromJson(Json json) => Patient(
        id: json['id'] as int,
        firstName: json['firstName'] as String,
        lastName: json['lastName'] as String,
        fullName: json['fullName'] as String,
        birthDate: parseDateRequired(json['birthDate']),
        age: json['age'] as int,
        gender: Gender.fromApi(json['gender'] as String),
        phone: json['phone'] as String,
        email: json['email'] as String?,
        address: json['address'] as String?,
        bloodGroup: json['bloodGroup'] as String?,
        emergencyContactName: json['emergencyContactName'] as String?,
        emergencyContactPhone: json['emergencyContactPhone'] as String?,
        archived: json['archived'] as bool,
        hasAccount: json['hasAccount'] as bool,
        createdAt: parseDate(json['createdAt']),
      );
}

/// Données du formulaire patient (création / modification).
class PatientInput {
  const PatientInput({
    required this.firstName,
    required this.lastName,
    required this.birthDate,
    required this.gender,
    required this.phone,
    this.email,
    this.address,
    this.bloodGroup,
    this.emergencyContactName,
    this.emergencyContactPhone,
  });

  final String firstName;
  final String lastName;
  final DateTime birthDate;
  final Gender gender;
  final String phone;
  final String? email;
  final String? address;
  final String? bloodGroup;
  final String? emergencyContactName;
  final String? emergencyContactPhone;

  Json toJson() => {
        'firstName': firstName,
        'lastName': lastName,
        'birthDate': '${birthDate.year.toString().padLeft(4, '0')}-${birthDate.month.toString().padLeft(2, '0')}-${birthDate.day.toString().padLeft(2, '0')}',
        'gender': gender.api,
        'phone': phone,
        'email': email,
        'address': address,
        'bloodGroup': bloodGroup,
        'emergencyContactName': emergencyContactName,
        'emergencyContactPhone': emergencyContactPhone,
      };
}

class MedicalRecord {
  const MedicalRecord({
    required this.patientId,
    required this.patientName,
    this.bloodGroup,
    this.allergies,
    this.chronicConditions,
    this.medicalHistory,
    this.surgicalHistory,
    this.familyHistory,
    this.currentTreatments,
    this.updatedAt,
  });

  final int patientId;
  final String patientName;
  final String? bloodGroup;
  final String? allergies;
  final String? chronicConditions;
  final String? medicalHistory;
  final String? surgicalHistory;
  final String? familyHistory;
  final String? currentTreatments;
  final DateTime? updatedAt;

  factory MedicalRecord.fromJson(Json json) => MedicalRecord(
        patientId: json['patientId'] as int,
        patientName: json['patientName'] as String,
        bloodGroup: json['bloodGroup'] as String?,
        allergies: json['allergies'] as String?,
        chronicConditions: json['chronicConditions'] as String?,
        medicalHistory: json['medicalHistory'] as String?,
        surgicalHistory: json['surgicalHistory'] as String?,
        familyHistory: json['familyHistory'] as String?,
        currentTreatments: json['currentTreatments'] as String?,
        updatedAt: parseDate(json['updatedAt']),
      );
}
