import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_call.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/page_result.dart';
import 'prescription_models.dart';

class PrescriptionRepository {
  PrescriptionRepository(this._dio);

  final Dio _dio;

  Future<PageResult<PrescriptionSummary>> search({int? patientId, int? consultationId, int page = 0, int size = 20}) =>
      _dio.getPage('/prescriptions', PrescriptionSummary.fromJson, query: {
        'patientId': patientId,
        'consultationId': consultationId,
        'page': page,
        'size': size,
        'sort': 'prescriptionDate,desc',
      });

  Future<Prescription> get(int id) async => Prescription.fromJson(await _dio.getJson('/prescriptions/$id'));

  Future<Prescription> create(int consultationId, String? recommendations, List<PrescriptionItem> items) async =>
      Prescription.fromJson(await _dio.postJson('/prescriptions', {
        'consultationId': consultationId,
        'recommendations': recommendations,
        'items': items.map((i) => i.toJson()).toList(),
      }));

  Future<Prescription> update(int id, String? recommendations, List<PrescriptionItem> items) async =>
      Prescription.fromJson(await _dio.putJson('/prescriptions/$id', {
        'recommendations': recommendations,
        'items': items.map((i) => i.toJson()).toList(),
      }));

  Future<Prescription> issue(int id) async => Prescription.fromJson(await _dio.patchJson('/prescriptions/$id/issue'));

  Future<Prescription> cancel(int id) async => Prescription.fromJson(await _dio.patchJson('/prescriptions/$id/cancel'));
}

final prescriptionRepositoryProvider =
    Provider<PrescriptionRepository>((ref) => PrescriptionRepository(ref.watch(dioProvider)));

final prescriptionProvider = FutureProvider.autoDispose.family<Prescription, int>(
    (ref, id) => ref.watch(prescriptionRepositoryProvider).get(id));

final consultationPrescriptionsProvider = FutureProvider.autoDispose.family<List<PrescriptionSummary>, int>(
    (ref, consultationId) async =>
        (await ref.watch(prescriptionRepositoryProvider).search(consultationId: consultationId, size: 50)).content);
