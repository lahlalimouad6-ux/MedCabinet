import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_call.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/page_result.dart';
import 'notification_models.dart';

class NotificationRepository {
  NotificationRepository(this._dio);

  final Dio _dio;

  Future<PageResult<AppNotification>> list({bool unreadOnly = false, int page = 0, int size = 20}) =>
      _dio.getPage('/notifications', AppNotification.fromJson,
          query: {'unread': unreadOnly, 'page': page, 'size': size, 'sort': 'createdAt,desc'});

  Future<int> unreadCount() async => (await _dio.getJson('/notifications/unread-count'))['count'] as int;

  Future<void> markAsRead(int id) => _dio.patchJson('/notifications/$id/read');

  Future<void> markAllAsRead() => _dio.patchJson('/notifications/read-all');
}

final notificationRepositoryProvider =
    Provider<NotificationRepository>((ref) => NotificationRepository(ref.watch(dioProvider)));

/// Compteur du badge de notifications (rafraîchi par invalidation).
final unreadCountProvider = FutureProvider.autoDispose<int>((ref) => ref.watch(notificationRepositoryProvider).unreadCount());
