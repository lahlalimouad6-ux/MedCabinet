import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_call.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/page_result.dart';
import '../../../core/utils/formatters.dart';
import 'doctor_models.dart';

class DoctorRepository {
  DoctorRepository(this._dio);

  final Dio _dio;

  Future<PageResult<Doctor>> search({String? query, String? specialty, bool? active, int page = 0, int size = 50}) =>
      _dio.getPage('/doctors', Doctor.fromJson,
          query: {'q': query, 'specialty': specialty, 'active': active, 'page': page, 'size': size});

  Future<List<String>> specialties() async =>
      (await _dio.apiGet<List<dynamic>>('/doctors/specialties')).cast<String>();

  Future<Doctor> get(int id) async => Doctor.fromJson(await _dio.getJson('/doctors/$id'));

  Future<Doctor> create(DoctorInput input) async => Doctor.fromJson(await _dio.postJson('/doctors', input.toJson()));

  Future<Doctor> update(int id, DoctorInput input) async =>
      Doctor.fromJson(await _dio.putJson('/doctors/$id', input.toJson()..remove('password')));

  Future<List<ScheduleItem>> replaceSchedules(int id, List<ScheduleItem> items) async {
    final data = await _dio.apiPut<List<dynamic>>('/doctors/$id/schedules',
        {'schedules': items.map((s) => s.toJson()).toList()});
    return data.map((e) => ScheduleItem.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<Unavailability>> unavailabilities(int id) async =>
      (await _dio.getList('/doctors/$id/unavailabilities')).map(Unavailability.fromJson).toList();

  Future<Unavailability> addUnavailability(int id, DateTime start, DateTime end, String? reason) async =>
      Unavailability.fromJson(await _dio.postJson('/doctors/$id/unavailabilities', {
        'startAt': Fmt.apiDateTime(start),
        'endAt': Fmt.apiDateTime(end),
        'reason': reason,
      }));

  Future<void> deleteUnavailability(int doctorId, int id) => _dio.deleteJson('/doctors/$doctorId/unavailabilities/$id');

  Future<List<TimeSlot>> availability(int id, DateTime date) async {
    final json = await _dio.getJson('/doctors/$id/availability', query: {'date': Fmt.apiDate(date)});
    return (json['slots'] as List).map((e) => TimeSlot.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<DoctorStats> stats(int id) async => DoctorStats.fromJson(await _dio.getJson('/doctors/$id/stats'));
}

/// Appels renvoyant une liste JSON brute (non paginée).
extension on Dio {
  Future<T> apiGet<T>(String path) => apiCall(() async => (await get<T>(path)).data as T);

  Future<T> apiPut<T>(String path, Object body) => apiCall(() async => (await put<T>(path, data: body)).data as T);
}

final doctorRepositoryProvider = Provider<DoctorRepository>((ref) => DoctorRepository(ref.watch(dioProvider)));

final doctorProvider = FutureProvider.autoDispose.family<Doctor, int>(
    (ref, id) => ref.watch(doctorRepositoryProvider).get(id));

/// Médecins actifs (sélecteurs de formulaires).
final activeDoctorsProvider = FutureProvider.autoDispose<List<Doctor>>(
    (ref) async => (await ref.watch(doctorRepositoryProvider).search(active: true, size: 100)).content);

final specialtiesProvider = FutureProvider.autoDispose<List<String>>(
    (ref) => ref.watch(doctorRepositoryProvider).specialties());
