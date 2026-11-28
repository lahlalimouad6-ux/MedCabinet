import 'package:dio/dio.dart';

import '../utils/json.dart';
import 'api_exception.dart';
import 'page_result.dart';

/// Exécute un appel API et convertit toute erreur Dio en [ApiException].
Future<T> apiCall<T>(Future<T> Function() request) async {
  try {
    return await request();
  } on DioException catch (e) {
    throw ApiException.fromDio(e);
  }
}

/// Raccourcis typés communs à tous les repositories.
extension DioJson on Dio {
  Future<Json> getJson(String path, {Map<String, dynamic>? query}) =>
      apiCall(() async => (await get<Json>(path, queryParameters: _clean(query))).data!);

  Future<List<Json>> getList(String path, {Map<String, dynamic>? query}) => apiCall(() async =>
      ((await get<List<dynamic>>(path, queryParameters: _clean(query))).data ?? []).cast<Json>());

  Future<PageResult<T>> getPage<T>(String path, T Function(Json) fromJson, {Map<String, dynamic>? query}) =>
      apiCall(() async => PageResult.fromJson((await get<Json>(path, queryParameters: _clean(query))).data!, fromJson));

  Future<Json> postJson(String path, [Object? body]) =>
      apiCall(() async => (await post<Json>(path, data: body)).data ?? <String, dynamic>{});

  Future<Json> putJson(String path, [Object? body]) =>
      apiCall(() async => (await put<Json>(path, data: body)).data ?? <String, dynamic>{});

  Future<Json> patchJson(String path, [Object? body]) =>
      apiCall(() async => (await patch<Json>(path, data: body)).data ?? <String, dynamic>{});

  Future<void> deleteJson(String path) => apiCall(() async => (await delete<void>(path)).data);

  static Map<String, dynamic>? _clean(Map<String, dynamic>? query) =>
      query == null ? null : (Map.of(query)..removeWhere((_, v) => v == null || (v is String && v.isEmpty)));
}
