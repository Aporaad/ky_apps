import 'package:dio/dio.dart';

import '../models/app_notification_model.dart';

/// طبقة اتصال الإشعارات — المكان الوحيد في الميزة الذي يلمس Dio.
/// Notifications data layer; the only feature layer allowed to touch Dio.
class NotificationRepository {
  NotificationRepository(this._dio);
  final Dio _dio;

  Future<List<AppNotificationModel>> fetchInbox({int limit = 100}) async {
    final items = <AppNotificationModel>[];
    var page = 1;
    var total = 0;

    do {
      final response = await _dio.get(
        '/notifications/inbox',
        queryParameters: {'page': page, 'limit': limit},
      );
      final body = response.data;
      if (body is! Map || body['success'] != true || body['data'] is! List) {
        return items;
      }

      final rows = (body['data'] as List)
          .whereType<Map>()
          .map((row) => AppNotificationModel.fromJson(
                Map<String, dynamic>.from(row),
              ))
          .toList(growable: false);
      items.addAll(rows);

      final meta = body['meta'];
      if (meta is Map) {
        total = int.tryParse('${meta['total'] ?? meta['TOTAL'] ?? ''}') ?? 0;
      }
      if (rows.isEmpty || rows.length < limit || items.length >= total) break;
      page++;
    } while (true);

    return items;
  }

  Future<void> acknowledge(int id) async {
    await _dio.post('/notifications/$id/ack');
  }

  Future<void> registerDevice({required String deviceToken, required String fcmToken,
    required String platform, required String deviceName}) async {
    await _dio.post('/auth/device/register', data: {
      'device_token': deviceToken, 'fcm_token': fcmToken,
      'platform': platform, 'device_name': deviceName,
    });
  }
}
