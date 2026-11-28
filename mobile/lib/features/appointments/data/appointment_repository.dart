import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_call.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/page_result.dart';
import '../../../core/utils/formatters.dart';
import 'appointment_models.dart';

class AppointmentRepository {
  AppointmentRepository(this._dio);

  final Dio _dio;

  /// Le backend restreint automatiquement le périmètre selon le rôle connecté.
  Future<PageResult<Appointment>> search({
    int? doctorId,
    int? patientId,
    AppointmentStatus? status,
    DateTime? from,
    DateTime? to,
    int page = 0,
    int size = 50,
    bool newestFirst = false,
  }) =>
      _dio.getPage('/appointments', Appointment.fromJson, query: {
        'doctorId': doctorId,
        'patientId': patientId,
        'status': status?.api,
        'from': from == null ? null : Fmt.apiDate(from),
        'to': to == null ? null : Fmt.apiDate(to),
        'page': page,
        'size': size,
        'sort': newestFirst ? 'startAt,desc' : 'startAt,asc',
      });

  Future<Appointment> get(int id) async => Appointment.fromJson(await _dio.getJson('/appointments/$id'));

  Future<Appointment> create({int? patientId, required int doctorId, required DateTime startAt, required String reason}) async =>
      Appointment.fromJson(await _dio.postJson('/appointments', {
        'patientId': patientId,
        'doctorId': doctorId,
        'startAt': Fmt.apiDateTime(startAt),
        'reason': reason,
      }));

  Future<Appointment> reschedule(int id, {required int doctorId, required DateTime startAt, required String reason}) async =>
      Appointment.fromJson(await _dio.putJson('/appointments/$id', {
        'doctorId': doctorId,
        'startAt': Fmt.apiDateTime(startAt),
        'reason': reason,
      }));

  Future<Appointment> changeStatus(int id, AppointmentStatus status, {String? reason}) async =>
      Appointment.fromJson(await _dio.patchJson('/appointments/$id/status', {'status': status.api, 'reason': reason}));
}

final appointmentRepositoryProvider =
    Provider<AppointmentRepository>((ref) => AppointmentRepository(ref.watch(dioProvider)));

final appointmentProvider = FutureProvider.autoDispose.family<Appointment, int>(
    (ref, id) => ref.watch(appointmentRepositoryProvider).get(id));

/// Filtre du calendrier : mois affiché et médecin éventuel.
typedef CalendarQuery = ({DateTime month, int? doctorId});

final calendarAppointmentsProvider = FutureProvider.autoDispose.family<List<Appointment>, CalendarQuery>((ref, q) async {
  final from = DateTime(q.month.year, q.month.month, 1).subtract(const Duration(days: 7));
  final to = DateTime(q.month.year, q.month.month + 1, 0).add(const Duration(days: 7));
  final page = await ref.watch(appointmentRepositoryProvider).search(doctorId: q.doctorId, from: from, to: to, size: 100);
  return page.content;
});
