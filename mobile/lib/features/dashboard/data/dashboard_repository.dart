import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_call.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/page_result.dart';
import 'dashboard_models.dart';

/// Tableaux de bord, paramètres du cabinet et journal d'audit.
class DashboardRepository {
  DashboardRepository(this._dio);

  final Dio _dio;

  Future<AdminDashboard> admin({int? year}) async =>
      AdminDashboard.fromJson(await _dio.getJson('/dashboard/admin', query: {'year': year}));

  Future<DoctorDashboard> doctor() async => DoctorDashboard.fromJson(await _dio.getJson('/dashboard/doctor'));

  Future<SecretaryDashboard> secretary() async => SecretaryDashboard.fromJson(await _dio.getJson('/dashboard/secretary'));

  Future<PatientDashboard> patient() async => PatientDashboard.fromJson(await _dio.getJson('/dashboard/patient'));

  Future<ClinicSettings> settings() async => ClinicSettings.fromJson(await _dio.getJson('/settings'));

  Future<ClinicSettings> updateSettings(ClinicSettings settings) async =>
      ClinicSettings.fromJson(await _dio.putJson('/settings', settings.toJson()));

  Future<PageResult<AuditEntry>> audit({String? entityType, int page = 0, int size = 30}) =>
      _dio.getPage('/audit-logs', AuditEntry.fromJson,
          query: {'entityType': entityType, 'page': page, 'size': size, 'sort': 'createdAt,desc'});
}

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) => DashboardRepository(ref.watch(dioProvider)));

final adminDashboardProvider = FutureProvider.autoDispose.family<AdminDashboard, int>(
    (ref, year) => ref.watch(dashboardRepositoryProvider).admin(year: year));
final doctorDashboardProvider = FutureProvider.autoDispose<DoctorDashboard>((ref) => ref.watch(dashboardRepositoryProvider).doctor());
final secretaryDashboardProvider =
    FutureProvider.autoDispose<SecretaryDashboard>((ref) => ref.watch(dashboardRepositoryProvider).secretary());
final patientDashboardProvider = FutureProvider.autoDispose<PatientDashboard>((ref) => ref.watch(dashboardRepositoryProvider).patient());

/// Paramètres publics du cabinet (en-tête des PDF, délai d'annulation...).
final clinicSettingsProvider = FutureProvider<ClinicSettings>((ref) => ref.watch(dashboardRepositoryProvider).settings());
