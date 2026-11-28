import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_call.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/page_result.dart';
import '../../auth/data/auth_models.dart';
import 'user_models.dart';

class UserRepository {
  UserRepository(this._dio);

  final Dio _dio;

  Future<PageResult<AppUser>> search({Role? role, String? query, int page = 0, int size = 20}) =>
      _dio.getPage('/users', AppUser.fromJson,
          query: {'role': role?.api, 'q': query, 'page': page, 'size': size, 'sort': 'lastName,asc'});

  Future<AppUser> get(int id) async => AppUser.fromJson(await _dio.getJson('/users/$id'));

  Future<AppUser> create({
    required String email,
    required String password,
    required Role role,
    required String firstName,
    required String lastName,
    String? phone,
  }) async =>
      AppUser.fromJson(await _dio.postJson('/users', {
        'email': email,
        'password': password,
        'role': role.api,
        'firstName': firstName,
        'lastName': lastName,
        'phone': phone,
      }));

  Future<AppUser> update(int id,
          {required String email, required String firstName, required String lastName, String? phone, String? newPassword}) async =>
      AppUser.fromJson(await _dio.putJson('/users/$id', {
        'email': email,
        'firstName': firstName,
        'lastName': lastName,
        'phone': phone,
        'newPassword': newPassword ?? '',
      }));

  Future<AppUser> setEnabled(int id, bool enabled) async =>
      AppUser.fromJson(await _dio.patchJson('/users/$id/status', {'enabled': enabled}));

  Future<void> delete(int id) => _dio.deleteJson('/users/$id');
}

final userRepositoryProvider = Provider<UserRepository>((ref) => UserRepository(ref.watch(dioProvider)));

final userProvider = FutureProvider.autoDispose.family<AppUser, int>((ref, id) => ref.watch(userRepositoryProvider).get(id));
