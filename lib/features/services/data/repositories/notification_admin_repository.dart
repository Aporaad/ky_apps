import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../models/notification_config_model.dart';
import '../models/service_notification_model.dart';
import 'service_result.dart';

class NotificationPage {
  const NotificationPage({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.total,
  });

  final List<ServiceNotificationModel> items;
  final int currentPage;
  final int lastPage;
  final int total;
}

class NotificationAdminRepository {
  NotificationAdminRepository(this._dioClient);

  final DioClient _dioClient;

  Future<NotificationPage> fetchNotifications({
    required String tab,
    String search = '',
    String eventType = '',
    int? userId,
    String dateFrom = '',
    String dateTo = '',
    String sortBy = 'created_on',
    String sortDir = 'desc',
    int page = 1,
    int perPage = 20,
    CancelToken? cancelToken,
  }) async {
    try {
      final res = await _dioClient.dio.get(
        '/services/notifications',
        queryParameters: {
          'tab': tab,
          if (search.isNotEmpty) 'search': search,
          if (eventType.isNotEmpty) 'event_type': eventType,
          if (userId != null) 'user_id': userId,
          if (dateFrom.isNotEmpty) 'date_from': dateFrom,
          if (dateTo.isNotEmpty) 'date_to': dateTo,
          'sort_by': sortBy,
          'sort_dir': sortDir,
          'page': page,
          'per_page': perPage,
        },
        cancelToken: cancelToken,
      );
      final body = res.data as Map<String, dynamic>;
      if (body['cancelled'] == true) {
        return const NotificationPage(
          items: [],
          currentPage: 1,
          lastPage: 1,
          total: 0,
        );
      }
      final rawList = (body['data'] as List?) ?? const [];
      final items = rawList
          .whereType<Map<String, dynamic>>()
          .map(ServiceNotificationModel.fromJson)
          .toList();
      final meta = (body['meta'] as Map<String, dynamic>?) ?? const {};
      return NotificationPage(
        items: items,
        currentPage: (meta['current_page'] as num?)?.toInt() ?? page,
        lastPage: (meta['last_page'] as num?)?.toInt() ?? 1,
        total: (meta['total'] as num?)?.toInt() ?? items.length,
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        return const NotificationPage(
          items: [],
          currentPage: 1,
          lastPage: 1,
          total: 0,
        );
      }
      rethrow;
    }
  }

  Future<ServiceResult> createNotification({
    required String sendMode, // 'direct' | 'queue'
    required int targetUserId,
    String? targetAccNo,
    required String title,
    required String body,
    required String eventType,
    String? refType,
    int? refId,
  }) async {
    try {
      final res = await _dioClient.dio.post(
        '/services/notifications',
        data: {
          'send_mode': sendMode,
          'target_user_id': targetUserId,
          if (targetAccNo != null && targetAccNo.isNotEmpty)
            'target_acc_no': targetAccNo,
          'title': title,
          'body': body,
          'event_type': eventType,
          if (refType != null && refType.isNotEmpty) 'ref_type': refType,
          if (refId != null) 'ref_id': refId,
        },
      );
      final data = res.data as Map<String, dynamic>;
      return ServiceResult(
        success: true,
        message: data['message']?.toString() ?? 'تم بنجاح',
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e));
    }
  }

  Future<ServiceResult> updateNotification(
    int id, {
    required int targetUserId,
    String? targetAccNo,
    required String title,
    required String body,
    required String eventType,
  }) async {
    try {
      final res = await _dioClient.dio.put(
        '/services/notifications/$id',
        data: {
          'target_user_id': targetUserId,
          'target_acc_no': targetAccNo,
          'title': title,
          'body': body,
          'event_type': eventType,
        },
      );
      final data = res.data as Map<String, dynamic>;
      return ServiceResult(
        success: true,
        message: data['message']?.toString() ?? 'تم التحديث',
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e));
    }
  }

  Future<ServiceResult> action(int id, String actionName) async {
    try {
      final res = await _dioClient.dio.post(
        '/services/notifications/$id/$actionName',
      );
      final data = res.data as Map<String, dynamic>;
      return ServiceResult(
        success: true,
        message: data['message']?.toString() ?? 'تم التنفيذ',
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e));
    }
  }

  Future<ServiceResult> deleteNotification(int id) async {
    try {
      final res = await _dioClient.dio.delete('/services/notifications/$id');
      final data = res.data as Map<String, dynamic>;
      return ServiceResult(
        success: true,
        message: data['message']?.toString() ?? 'تم الحذف',
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e));
    }
  }

  Future<ServiceResult> bulkAction(
    String actionName,
    List<int> ids,
  ) async {
    try {
      final res = await _dioClient.dio.post(
        '/services/notifications/bulk/$actionName',
        data: {'ids': ids},
      );
      final data = res.data as Map<String, dynamic>;
      return ServiceResult(
        success: true,
        message: data['message']?.toString() ?? 'تم التنفيذ',
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e));
    }
  }

  Future<ServiceResult> getConfig() async {
    try {
      final res = await _dioClient.dio.get('/services/notifications/config');
      final body = res.data as Map<String, dynamic>;
      final cfg = NotificationConfigModel.fromJson(
        (body['data'] as Map<String, dynamic>?) ?? const {},
      );
      return ServiceResult(success: true, message: '', data: cfg);
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e));
    }
  }

  Future<ServiceResult> updateConfig(NotificationConfigModel config) async {
    try {
      final res = await _dioClient.dio.put(
        '/services/notifications/config',
        data: config.toJson(),
      );
      final body = res.data as Map<String, dynamic>;
      return ServiceResult(
        success: true,
        message: body['message']?.toString() ?? 'تم حفظ الإعدادات',
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e));
    }
  }

  Future<ServiceResult> testConnection(String apiBaseUrl) async {
    try {
      final res = await _dioClient.dio.post(
        '/services/notifications/config/test',
        data: {'API_BASE_URL': apiBaseUrl},
      );
      final body = res.data as Map<String, dynamic>;
      if (body['success'] == true) {
        return ServiceResult(
          success: true,
          message: body['message']?.toString() ?? 'الاتصال ناجح',
          data: body['data'],
        );
      }
      return ServiceResult(
        success: false,
        message: body['message']?.toString() ?? 'فشل الاتصال بالخدمة',
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e));
    }
  }
}
