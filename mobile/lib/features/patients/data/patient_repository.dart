import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_call.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/page_result.dart';
import 'patient_models.dart';

class PatientRepository {
  PatientRepository(this._dio);

  final Dio _dio;

  Future<PageResult<Patient>> search({String? query, Gender? gender, bool archived = false, int page = 0, int size = 20}) =>
      _dio.getPage('/patients', Patient.fromJson, query: {
        'q': query,
        'gender': gender?.api,
        'archived': archived,
        'page': page,
        'size': size,
        'sort': 'lastName,asc',
      });

  Future<Patient> get(int id) async => Patient.fromJson(await _dio.getJson('/patients/$id'));

  Future<Patient> me() async => Patient.fromJson(await _dio.getJson('/patients/me'));

  Future<Patient> create(PatientInput input) async => Patient.fromJson(await _dio.postJson('/patients', input.toJson()));

  Future<Patient> update(int id, PatientInput input) async =>
      Patient.fromJson(await _dio.putJson('/patients/$id', input.toJson()));

  Future<Patient> setArchived(int id, bool archived) async =>
      Patient.fromJson(await _dio.patchJson('/patients/$id/archive', {'archived': archived}));

  Future<Patient> createAccount(int id, String password) async =>
      Patient.fromJson(await _dio.postJson('/patients/$id/account', {'password': password}));

  Future<MedicalRecord> medicalRecord(int patientId) async =>
      MedicalRecord.fromJson(await _dio.getJson('/patients/$patientId/medical-record'));

  Future<MedicalRecord> updateMedicalRecord(int patientId, Map<String, String?> fields) async =>
      MedicalRecord.fromJson(await _dio.putJson('/patients/$patientId/medical-record', fields));
}

final patientRepositoryProvider = Provider<PatientRepository>((ref) => PatientRepository(ref.watch(dioProvider)));

final patientProvider = FutureProvider.autoDispose.family<Patient, int>(
    (ref, id) => ref.watch(patientRepositoryProvider).get(id));

final medicalRecordProvider = FutureProvider.autoDispose.family<MedicalRecord, int>(
    (ref, patientId) => ref.watch(patientRepositoryProvider).medicalRecord(patientId));
