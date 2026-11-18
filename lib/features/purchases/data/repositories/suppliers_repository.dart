import 'package:dio/dio.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../models/purchase_supplier_models.dart';
import 'purchases_repository.dart';

/// مستودع الموردين — سجلهم وكشوفهم، الوحيد الذي يلمس Dio داخل هذا الجزء
/// The suppliers repository — the registry and its statements, the only Dio touchpoint here.
class SuppliersRepository {
  const SuppliersRepository({required this.client});

  final DioClient client;

  /// قائمة الموردين: بحث بالاسم/الرقم/الهاتف، وفلاتر العملة والرصيد والنشاط، وفرز وتصفح
  /// The supplier list: search and currency/balance/activity filters, sort and paging.
  Future<PurchasePage<SupplierModel>> fetchSuppliers({
    String search = '',
    int? curNo,
    String? balanceState,
    DateTime? activeFrom,
    String sort = 'name',
    bool sortDesc = false,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await client.dio.get(
        ApiConstants.purchasesSuppliers,
        queryParameters: {
          if (search.trim().isNotEmpty) 'search': search.trim(),
          if (curNo != null) 'cur_no': curNo,
          if (balanceState != null) 'balance_state': balanceState,
          if (activeFrom != null) 'active_from': _date(activeFrom),
          'sort': sort,
          'dir': sortDesc ? 'desc' : 'asc',
          'page': page,
          'limit': limit,
        },
        cancelToken: cancelToken,
      );

      final body = _map(response.data);
      final meta = body['meta'] is Map ? _map(body['meta']) : const {};

      return PurchasePage(
        items: _list(body['data']).map(SupplierModel.fromJson).toList(),
        total: meta['total'] is int ? meta['total'] as int : 0,
        page: meta['page'] is int ? meta['page'] as int : page,
        pages: meta['pages'] is int ? meta['pages'] as int : 1,
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) return const PurchasePage.empty();
      throw _error(e);
    }
  }

  /// قائمة مختصرة لمنتقيات النماذج
  /// A compact list for form pickers.
  Future<List<SupplierOption>> fetchOptions({
    String search = '',
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await client.dio.get(
        ApiConstants.purchasesSupplierOptions,
        queryParameters: {if (search.trim().isNotEmpty) 'search': search.trim()},
        cancelToken: cancelToken,
      );

      return _list(_map(response.data)['data'])
          .map(SupplierOption.fromJson)
          .toList();
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) return const [];
      throw _error(e);
    }
  }

  Future<SupplierModel> fetchSupplier(int provNo, {CancelToken? cancelToken}) async {
    final data = await _get(ApiConstants.purchasesSupplier(provNo), cancelToken);
    return SupplierModel.fromJson(_map(data));
  }

  Future<SupplierStatement> fetchStatement(
    int provNo, {
    DateTime? fromDate,
    DateTime? toDate,
    CancelToken? cancelToken,
  }) async {
    final data = await _get(
      ApiConstants.purchasesSupplierStatement(provNo),
      cancelToken,
      query: {
        if (fromDate != null) 'from_date': _date(fromDate),
        if (toDate != null) 'to_date': _date(toDate),
      },
    );

    return SupplierStatement.fromJson(_map(data));
  }

  /// الرقم التالي للمورد والحساب المقترح للعملة المختارة
  /// The next supplier number and the projected account for the chosen currency.
  Future<Map<String, dynamic>> fetchNextNumber(
    int curNo, {
    CancelToken? cancelToken,
  }) async {
    final data = await _get(
      ApiConstants.purchasesSupplierNextNumber,
      cancelToken,
      query: {'cur_no': curNo},
    );

    return _map(data);
  }

  Future<Map<String, dynamic>> createSupplier(
    Map<String, dynamic> payload, {
    CancelToken? cancelToken,
  }) async {
    final data = await _post(ApiConstants.purchasesSuppliers, payload, cancelToken);
    return _map(data);
  }

  Future<Map<String, dynamic>> updateSupplier(
    int provNo,
    Map<String, dynamic> payload, {
    CancelToken? cancelToken,
  }) async {
    final data = await _put(
      ApiConstants.purchasesSupplier(provNo),
      payload,
      cancelToken,
    );
    return _map(data);
  }

  Future<void> deleteSupplier(int provNo) async {
    try {
      await client.dio.delete(ApiConstants.purchasesSupplier(provNo));
    } on DioException catch (e) {
      throw _error(e);
    }
  }

  Future<void> logActivity(int provNo) async {
    try {
      await client.dio.post(ApiConstants.purchasesSupplierActivity(provNo), data: const {});
    } on DioException catch (e) {
      throw _error(e);
    }
  }

  // ── helpers ─────────────────────────────────────────────

  Future<dynamic> _get(
    String path,
    CancelToken? cancelToken, {
    Map<String, dynamic>? query,
  }) async {
    try {
      final response = await client.dio.get(
        path,
        queryParameters: query,
        cancelToken: cancelToken,
      );
      final body = _map(response.data);

      if (body['success'] == true) return body['data'];

      throw PurchasesException((body['message'] ?? 'تعذّر تنفيذ الطلب').toString());
    } on DioException catch (e) {
      throw _error(e);
    }
  }

  Future<dynamic> _post(
    String path,
    Map<String, dynamic> payload,
    CancelToken? cancelToken,
  ) async {
    try {
      final response = await client.dio.post(
        path,
        data: payload,
        cancelToken: cancelToken,
      );
      final body = _map(response.data);

      if (body['success'] == true) return body['data'];

      throw PurchasesException(
        (body['message'] ?? 'تعذّر تنفيذ الطلب').toString(),
        errors: body['errors'] is Map ? _map(body['errors']) : const {},
      );
    } on DioException catch (e) {
      throw _error(e);
    }
  }

  Future<dynamic> _put(
    String path,
    Map<String, dynamic> payload,
    CancelToken? cancelToken,
  ) async {
    try {
      final response = await client.dio.put(
        path,
        data: payload,
        cancelToken: cancelToken,
      );
      final body = _map(response.data);

      if (body['success'] == true) return body['data'];

      throw PurchasesException(
        (body['message'] ?? 'تعذّر تنفيذ الطلب').toString(),
        errors: body['errors'] is Map ? _map(body['errors']) : const {},
      );
    } on DioException catch (e) {
      throw _error(e);
    }
  }

  PurchasesException _error(DioException e) {
    final data = e.response?.data;

    if (data is Map) {
      final body = _map(data);

      return PurchasesException(
        (body['message'] ?? e.message ?? 'تعذّر الاتصال بالخادم').toString(),
        errors: body['errors'] is Map ? _map(body['errors']) : const {},
      );
    }

    return PurchasesException(e.message ?? 'تعذّر الاتصال بالخادم');
  }

  Map<String, dynamic> _map(dynamic value) =>
      value is Map ? value.cast<String, dynamic>() : const {};

  List<Map<String, dynamic>> _list(dynamic value) {
    if (value is! List) return const [];
    return value.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
  }

  String _date(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
