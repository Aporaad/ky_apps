import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../models/message_filter.dart';
import '../models/message_model.dart';
import '../models/message_page.dart';
import '../models/message_trail_model.dart';
import 'service_result.dart';

/// مستودع قناة رسائل (SMS أو واتساب) — المسار يختلف حسب القناة
/// Message-channel repository (SMS or WhatsApp) — the base path differs per channel.
///
/// كل مسار هنا مطابق لعقد الخادم في `MessageChannelController`: القائمة بفلاترها، التفاصيل،
/// الإنشاء (طابور أو مباشر)، التعديل، الحذف، الإيقاف/الاستئناف/الإرسال الفوري/إعادة الإرسال،
/// والدفعات، وسجلّا المحاولات والحالات (واتساب فقط).
/// Every path mirrors the server contract in MessageChannelController.
class MessageRepository {
  final DioClient client;
  final String basePath;

  MessageRepository({required this.client, required this.basePath});

  /// صفحة من السجل تحت فلتر كامل
  /// One log page under a complete filter.
  Future<MessagePage> fetchPage(
    MessageFilter filter, {
    int page = 1,
    int limit = 50,
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        '$basePath/messages',
        queryParameters: filter.toQuery(page: page, limit: limit),
        cancelToken: cancelToken,
      );
      final body = resp.data as Map<String, dynamic>;
      if (body['success'] == true) return MessagePage.fromJson(body);

      return const MessagePage();
    } catch (e) {
      if (e is DioException && CancelToken.isCancel(e)) return const MessagePage();
      rethrow;
    }
  }

  Future<MessageModel?> fetchMessage(int id, {CancelToken? cancelToken}) async {
    try {
      final resp = await client.dio.get(
        '$basePath/messages/$id',
        cancelToken: cancelToken,
      );
      final body = resp.data as Map<String, dynamic>;
      if (body['success'] == true && body['data'] != null) {
        return MessageModel.fromJson(Map<String, dynamic>.from(body['data'] as Map));
      }
      return null;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) return null;
      rethrow;
    }
  }

  /// إنشاء رسالة — `mode`: queue (افتراضي) أو direct (واتساب فقط)
  /// Create a message — `mode`: queue (default) or direct (WhatsApp only).
  Future<ServiceResult> enqueue(Map<String, dynamic> data) async {
    try {
      final resp = await client.dio.post('$basePath/messages', data: data);
      final body = resp.data as Map<String, dynamic>;
      return ServiceResult(
        success: body['success'] == true,
        message: (body['message'] ?? '').toString(),
        data: body,
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e), data: e.response?.data);
    }
  }

  Future<ServiceResult> update(int id, Map<String, dynamic> data) async {
    try {
      final resp = await client.dio.put('$basePath/messages/$id', data: data);
      final body = resp.data as Map<String, dynamic>;
      return ServiceResult(
        success: body['success'] == true,
        message: (body['message'] ?? '').toString(),
        data: body,
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e), data: e.response?.data);
    }
  }

  Future<ServiceResult> delete(int id) async {
    try {
      final resp = await client.dio.delete('$basePath/messages/$id');
      final body = resp.data as Map<String, dynamic>;
      return ServiceResult(
        success: body['success'] == true,
        message: (body['message'] ?? '').toString(),
        data: body,
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e), data: e.response?.data);
    }
  }

  Future<ServiceResult> pause(int id) => _act(id, 'pause');

  Future<ServiceResult> resume(int id) => _act(id, 'resume');

  Future<ServiceResult> sendNow(int id) => _act(id, 'send-now');

  Future<ServiceResult> resend(int id) => _act(id, 'resend');

  /// دفعة: resend | pause | delete
  /// A batch: resend | pause | delete.
  Future<ServiceResult> bulk(String action, List<int> ids) async {
    try {
      final resp = await client.dio.post(
        '$basePath/messages/bulk/$action',
        data: {'ids': ids},
      );
      final body = resp.data as Map<String, dynamic>;
      return ServiceResult(
        success: body['success'] == true,
        message: (body['message'] ?? '').toString(),
        data: body,
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e), data: e.response?.data);
    }
  }

  Future<List<MessageAttemptModel>> fetchAttempts(int id) async {
    final resp = await client.dio.get('$basePath/messages/$id/attempts');
    final body = resp.data as Map<String, dynamic>;
    final list = body['data'] as List? ?? [];

    return list
        .whereType<Map>()
        .map((e) => MessageAttemptModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<List<MessageHistoryModel>> fetchHistory(int id) async {
    final resp = await client.dio.get('$basePath/messages/$id/history');
    final body = resp.data as Map<String, dynamic>;
    final list = body['data'] as List? ?? [];

    return list
        .whereType<Map>()
        .map((e) => MessageHistoryModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<ServiceResult> _act(int id, String action) async {
    try {
      final resp = await client.dio.post('$basePath/messages/$id/$action');
      final body = resp.data as Map<String, dynamic>;
      return ServiceResult(
        success: body['success'] == true,
        message: (body['message'] ?? '').toString(),
        data: body,
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e), data: e.response?.data);
    }
  }
}
