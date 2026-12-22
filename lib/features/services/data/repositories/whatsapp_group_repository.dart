import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../models/whatsapp_group_model.dart';
import 'service_result.dart';

/// صفحة من مجموعات واتساب — الصفوف مع بيانات الترقيم
/// One page of WhatsApp groups — rows plus pagination metadata.
class WhatsAppGroupsPage {
  final List<WhatsAppGroupModel> rows;
  final int total;
  final int page;
  final int limit;
  final int pages;

  const WhatsAppGroupsPage({
    this.rows = const [],
    this.total = 0,
    this.page = 1,
    this.limit = 100,
    this.pages = 1,
  });
}

/// مستودع مجموعات واتساب — CRUD وتفعيل/تعطيل على `/whatsapp/groups`
/// WhatsApp groups repository — CRUD and toggle on `/whatsapp/groups`.
class WhatsAppGroupRepository {
  final DioClient client;

  WhatsAppGroupRepository({required this.client});

  /// قائمة المجموعات ببحث وتصفية (نشط/غير نشط) وترتيب وترقيم
  /// Groups list with search, active filter, sort, and pagination.
  Future<WhatsAppGroupsPage> fetchGroups({
    String search = '',
    bool? active,
    String sort = 'seq',
    String dir = 'asc',
    int page = 1,
    int limit = 100,
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        '/whatsapp/groups',
        queryParameters: {
          if (search.trim().isNotEmpty) 'search': search.trim(),
          if (active != null) 'active': active ? 1 : 0,
          'sort': sort,
          'dir': dir,
          'page': page,
          'limit': limit,
        },
        cancelToken: cancelToken,
      );
      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) return const WhatsAppGroupsPage();

      final list = body['data'] as List? ?? [];
      final meta = body['meta'] is Map ? Map<String, dynamic>.from(body['meta'] as Map) : const <String, dynamic>{};

      return WhatsAppGroupsPage(
        rows: list
            .whereType<Map>()
            .map((e) => WhatsAppGroupModel.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        total: _parseInt(meta['total']) ?? list.length,
        page: _parseInt(meta['page']) ?? page,
        limit: _parseInt(meta['limit']) ?? limit,
        pages: _parseInt(meta['pages']) ?? 1,
      );
    } catch (e) {
      if (e is DioException && CancelToken.isCancel(e)) return const WhatsAppGroupsPage();
      rethrow;
    }
  }

  Future<ServiceResult> create(Map<String, dynamic> data) async {
    try {
      final resp = await client.dio.post('/whatsapp/groups', data: data);
      final body = resp.data as Map<String, dynamic>;
      return ServiceResult(
        success: body['success'] == true,
        message: (body['message'] ?? '').toString(),
        data: body['data'] ?? body,
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e), data: e.response?.data);
    }
  }

  Future<ServiceResult> update(int id, Map<String, dynamic> data) async {
    try {
      final resp = await client.dio.put('/whatsapp/groups/$id', data: data);
      final body = resp.data as Map<String, dynamic>;
      return ServiceResult(
        success: body['success'] == true,
        message: (body['message'] ?? '').toString(),
        data: body['data'] ?? body,
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e), data: e.response?.data);
    }
  }

  Future<ServiceResult> delete(int id) async {
    try {
      final resp = await client.dio.delete('/whatsapp/groups/$id');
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

  Future<ServiceResult> toggle(int id) async {
    try {
      final resp = await client.dio.post('/whatsapp/groups/$id/toggle');
      final body = resp.data as Map<String, dynamic>;
      return ServiceResult(
        success: body['success'] == true,
        message: (body['message'] ?? '').toString(),
        data: body['data'] ?? body,
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e), data: e.response?.data);
    }
  }

  static int? _parseInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is double) return v.toInt();
    return int.tryParse(v.toString());
  }
}
