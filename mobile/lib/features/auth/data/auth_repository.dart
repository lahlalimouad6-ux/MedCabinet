import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_call.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/formatters.dart';
import 'auth_models.dart';

class AuthRepository {
  AuthRepository(this._dio);

  final Dio _dio;

  Future<AuthResult> login(String email, String password) async => AuthResult.fromJson(
      await _dio.postJson('/auth/login', {'email': email.trim(), 'password': password, 'deviceInfo': 'MediCabinet mobile'}));

  Future<AuthResult> register(RegisterData data) async => AuthResult.fromJson(await _dio.postJson('/auth/register', {
        'firstName': data.firstName,
        'lastName': data.lastName,
        'email': data.email.trim(),
        'password': data.password,
        'phone': data.phone,
        'birthDate': Fmt.apiDate(data.birthDate),
        'gender': data.gender,
      }));

  Future<SessionUser> me() async => SessionUser.fromJson(await _dio.getJson('/auth/me'));

  Future<SessionUser> updateProfile({required String firstName, required String lastName, String? phone}) async =>
      SessionUser.fromJson(await _dio.putJson('/auth/me', {'firstName': firstName, 'lastName': lastName, 'phone': phone}));

  Future<void> changePassword(String current, String newPassword) =>
      _dio.putJson('/auth/me/password', {'currentPassword': current, 'newPassword': newPassword});

  Future<String> forgotPassword(String email) async =>
      (await _dio.postJson('/auth/forgot-password', {'email': email.trim()}))['message'] as String;

  Future<String> resetPassword(String token, String newPassword) async =>
      (await _dio.postJson('/auth/reset-password', {'token': token.trim(), 'newPassword': newPassword}))['message'] as String;

  Future<void> logout(String refreshToken) => _dio.postJson('/auth/logout', {'refreshToken': refreshToken});
}

final authRepositoryProvider = Provider<AuthRepository>((ref) => AuthRepository(ref.watch(dioProvider)));
