import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_call.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/page_result.dart';
import 'consultation_models.dart';

class ConsultationRepository {
  ConsultationRepository(this._dio);

  final Dio _dio;

  Future<PageResult<Consultation>> search({int? patientId, int page = 0, int size = 20}) =>
      _dio.getPage('/consultations', Consultation.fromJson,
          query: {'patientId': patientId, 'page': page, 'size': size, 'sort': 'consultationDate,desc'});

  Future<Consultation> get(int id) async => Consultation.fromJson(await _dio.getJson('/consultations/$id'));

  Future<Consultation> create(ConsultationInput input, {int? appointmentId, int? patientId}) async =>
      Consultation.fromJson(await _dio.postJson('/consultations', {
        ...input.toJson(),
        'appointmentId': appointmentId,
        'patientId': patientId,
      }));

  Future<Consultation> update(int id, ConsultationInput input) async =>
      Consultation.fromJson(await _dio.putJson('/consultations/$id', input.toJson()));

  Future<Consultation> complete(int id) async =>
      Consultation.fromJson(await _dio.patchJson('/consultations/$id/complete'));
}

final consultationRepositoryProvider =
    Provider<ConsultationRepository>((ref) => ConsultationRepository(ref.watch(dioProvider)));

final consultationProvider = FutureProvider.autoDispose.family<Consultation, int>(
    (ref, id) => ref.watch(consultationRepositoryProvider).get(id));
