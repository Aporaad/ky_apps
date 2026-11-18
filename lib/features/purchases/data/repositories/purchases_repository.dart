import 'package:dio/dio.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../models/purchase_form_models.dart';
import '../models/purchase_invoice_models.dart';
import '../models/purchase_meta_models.dart';
import '../models/purchase_return_models.dart';

/// خطأ قسم المشتريات — يحمل أخطاء الحقول كما يعيدها الخادم (422)
/// The purchases error — carrying the server's field errors on 422.
class PurchasesException implements Exception {
  const PurchasesException(this.message, {this.errors = const {}});

  final String message;
  final Map<String, dynamic> errors;

  String get displayMessage => message;

  /// أول خطأ حقل معروض / the first field error, when present.
  String? get firstFieldError {
    for (final value in errors.values) {
      if (value is List && value.isNotEmpty) return value.first.toString();
      if (value is String && value.isNotEmpty) return value;
    }
    return null;
  }

  @override
  String toString() => message;
}

/// صفحة نتائج عامة لقسم المشتريات
/// A generic result page for the purchases module.
class PurchasePage<T> {
  const PurchasePage({
    required this.items,
    required this.total,
    required this.page,
    required this.pages,
  });

  const PurchasePage.empty()
    : items = const [],
      total = 0,
      page = 1,
      pages = 1;

  final List<T> items;
  final int total;
  final int page;
  final int pages;

  bool get isEmpty => items.isEmpty;
  bool get hasMore => page < pages;
}

/// مستودع المشتريات — الوحيد الذي يلمس Dio؛ فواتير ومردودات ومراجع وتقارير.
/// The purchases repository — the only layer touching Dio: invoices, returns, references
/// and reports.
///
/// كل مفتاح تنقل مركّب (رقم، سنة) لأن الرقم وحده غير فريد عبر السنوات.
/// Every navigation key is the composite (number, year).
class PurchasesRepository {
  const PurchasesRepository({required this.client});

  final DioClient client;

  // ── المراجع والمنتقيات ──────────────────────────────────

  /// مراجع النموذج: الأنواع والمخازن والعملات وحسابات الدفع
  /// The form reference: types, stores, currencies and cash accounts.
  Future<PurchaseReference> fetchReference({CancelToken? cancelToken}) async {
    final data = await _get(ApiConstants.purchasesReference, cancelToken: cancelToken);
    return PurchaseReference.fromJson(_map(data));
  }

  /// بحث الأصناف في منتَقي السطور
  /// Search the items in the line picker.
  Future<List<PurchaseItemOption>> searchItems({
    String search = '',
    int limit = 30,
    CancelToken? cancelToken,
  }) async {
    final data = await _getList(
      ApiConstants.purchasesItems,
      query: {
        if (search.trim().isNotEmpty) 'search': search.trim(),
        'limit': limit,
      },
      cancelToken: cancelToken,
    );

    return data.map(PurchaseItemOption.fromJson).toList();
  }

  /// أصناف صنف واحد الفرعية (الباركود) — إلزامية في المشتريات
  /// The sub items of one item — mandatory on purchase lines.
  Future<List<PurchaseSubItemOption>> fetchSubItems(
    int sanfNo, {
    CancelToken? cancelToken,
  }) async {
    final data = await _getList(
      ApiConstants.purchasesItems,
      query: {'sanf_no': sanfNo},
      cancelToken: cancelToken,
    );

    return data.map(PurchaseSubItemOption.fromJson).toList();
  }

  /// حسابات الدفع النقدي (صناديق وبنوك)
  /// The cash and bank accounts.
  Future<List<PurchaseCashAccount>> fetchCashAccounts({
    CancelToken? cancelToken,
  }) async {
    final data = await _getList(ApiConstants.purchasesCashAccounts, cancelToken: cancelToken);
    return data.map(PurchaseCashAccount.fromJson).toList();
  }

  /// خيارات فلترة الفواتير
  /// The invoice filter facets.
  Future<PurchaseFilterOptions> fetchInvoiceFilters({CancelToken? cancelToken}) async {
    final data = await _get(
      ApiConstants.purchasesInvoiceFilters,
      cancelToken: cancelToken,
    );
    return PurchaseFilterOptions.fromJson(_map(data));
  }

  /// خيارات فلترة المردودات — نفس الشكل بخيارات أقل
  /// The return filter facets — same shape with fewer facets.
  Future<PurchaseFilterOptions> fetchReturnFilters({CancelToken? cancelToken}) async {
    final data = await _get(
      ApiConstants.purchasesReturnFilters,
      cancelToken: cancelToken,
    );
    return PurchaseFilterOptions.fromJson(_map(data));
  }

  // ── الفواتير ────────────────────────────────────────────

  Future<PurchasePage<PurchaseInvoiceSummary>> fetchInvoices({
    String search = '',
    DateTime? fromDate,
    DateTime? toDate,
    int? billType,
    int? provNo,
    int? accNo,
    int? storeNo,
    int? curNo,
    int? year,
    int? branch,
    String? status,
    String? hasReturns,
    double? minAmount,
    double? maxAmount,
    String sort = 'date',
    bool sortDesc = true,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    final response = await _raw(
      () => client.dio.get(
        ApiConstants.purchasesInvoices,
        queryParameters: {
          if (search.trim().isNotEmpty) 'search': search.trim(),
          if (fromDate != null) 'from_date': _date(fromDate),
          if (toDate != null) 'to_date': _date(toDate),
          if (billType != null) 'bill_type': billType,
          if (provNo != null) 'prov_no': provNo,
          if (accNo != null) 'acc_no': accNo,
          if (storeNo != null) 'store_no': storeNo,
          if (curNo != null) 'cur_no': curNo,
          if (year != null) 'year': year,
          if (branch != null) 'branch': branch,
          if (status != null) 'status': status,
          if (hasReturns != null) 'has_returns': hasReturns,
          if (minAmount != null) 'min_amount': minAmount,
          if (maxAmount != null) 'max_amount': maxAmount,
          'sort': sort,
          'dir': sortDesc ? 'desc' : 'asc',
          'page': page,
          'limit': limit,
        },
        cancelToken: cancelToken,
      ),
      cancelToken,
      const PurchasePage<PurchaseInvoiceSummary>.empty(),
    );

    if (response == null) return const PurchasePage.empty();

    final body = _body(response);
    final meta = body['meta'] is Map ? _map(body['meta']) : const {};

    return PurchasePage(
      items: _list(body['data']).map(PurchaseInvoiceSummary.fromJson).toList(),
      total: meta['total'] is int ? meta['total'] as int : 0,
      page: meta['page'] is int ? meta['page'] as int : page,
      pages: meta['pages'] is int ? meta['pages'] as int : 1,
    );
  }

  Future<PurchaseInvoiceDetail> fetchInvoice(
    int billNo,
    int year, {
    CancelToken? cancelToken,
  }) async {
    final data = await _get(
      ApiConstants.purchasesInvoice(billNo, year),
      cancelToken: cancelToken,
    );
    return PurchaseInvoiceDetail.fromJson(_map(data));
  }

  /// السطور القابلة للرد — تُمرَّر `excludeReturnNo` عند تعديل مردود قائم
  /// The returnable lines — pass excludeReturnNo while editing an existing return.
  Future<PurchaseReturnableInvoice> fetchReturnable(
    int billNo,
    int year, {
    int? excludeReturnNo,
    int? excludeReturnYear,
    CancelToken? cancelToken,
  }) async {
    final data = await _get(
      ApiConstants.purchasesInvoiceReturnable(billNo, year),
      query: {
        if (excludeReturnNo != null) 'exclude_return_no': excludeReturnNo,
        if (excludeReturnYear != null) 'exclude_return_year': excludeReturnYear,
      },
      cancelToken: cancelToken,
    );
    return PurchaseReturnableInvoice.fromJson(_map(data));
  }

  Future<Map<String, dynamic>> createInvoice(
    PurchaseInvoicePayload payload, {
    CancelToken? cancelToken,
  }) async {
    final data = await _post(
      ApiConstants.purchasesInvoices,
      payload.toJson(),
      cancelToken: cancelToken,
    );
    return _map(data);
  }

  Future<Map<String, dynamic>> updateInvoice(
    int billNo,
    int year,
    PurchaseInvoicePayload payload, {
    CancelToken? cancelToken,
  }) async {
    final data = await _put(
      ApiConstants.purchasesInvoice(billNo, year),
      payload.toJson(),
      cancelToken: cancelToken,
    );
    return _map(data);
  }

  Future<void> deleteInvoice(int billNo, int year) async {
    await _delete(ApiConstants.purchasesInvoice(billNo, year));
  }

  Future<void> logInvoiceActivity(int billNo, int year) async {
    await _post(
      ApiConstants.purchasesInvoiceActivity(billNo, year),
      const {},
    );
  }

  // ── المردودات ───────────────────────────────────────────

  Future<PurchasePage<PurchaseReturnSummary>> fetchReturns({
    String search = '',
    DateTime? fromDate,
    DateTime? toDate,
    int? billType,
    int? storeNo,
    int? curNo,
    int? year,
    int? billNo,
    String sort = 'date',
    bool sortDesc = true,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    final response = await _raw(
      () => client.dio.get(
        ApiConstants.purchasesReturns,
        queryParameters: {
          if (search.trim().isNotEmpty) 'search': search.trim(),
          if (fromDate != null) 'from_date': _date(fromDate),
          if (toDate != null) 'to_date': _date(toDate),
          if (billType != null) 'bill_type': billType,
          if (storeNo != null) 'store_no': storeNo,
          if (curNo != null) 'cur_no': curNo,
          if (year != null) 'year': year,
          if (billNo != null) 'bill_no': billNo,
          'sort': sort,
          'dir': sortDesc ? 'desc' : 'asc',
          'page': page,
          'limit': limit,
        },
        cancelToken: cancelToken,
      ),
      cancelToken,
      const PurchasePage<PurchaseReturnSummary>.empty(),
    );

    if (response == null) return const PurchasePage.empty();

    final body = _body(response);
    final meta = body['meta'] is Map ? _map(body['meta']) : const {};

    return PurchasePage(
      items: _list(body['data']).map(PurchaseReturnSummary.fromJson).toList(),
      total: meta['total'] is int ? meta['total'] as int : 0,
      page: meta['page'] is int ? meta['page'] as int : page,
      pages: meta['pages'] is int ? meta['pages'] as int : 1,
    );
  }

  Future<PurchaseReturnDetail> fetchReturn(
    int returnNo,
    int year, {
    CancelToken? cancelToken,
  }) async {
    final data = await _get(
      ApiConstants.purchasesReturn(returnNo, year),
      cancelToken: cancelToken,
    );
    return PurchaseReturnDetail.fromJson(_map(data));
  }

  Future<Map<String, dynamic>> createReturn(
    PurchaseReturnPayload payload, {
    CancelToken? cancelToken,
  }) async {
    final data = await _post(
      ApiConstants.purchasesReturns,
      payload.toJson(),
      cancelToken: cancelToken,
    );
    return _map(data);
  }

  Future<Map<String, dynamic>> updateReturn(
    int returnNo,
    int year,
    PurchaseReturnPayload payload, {
    CancelToken? cancelToken,
  }) async {
    final data = await _put(
      ApiConstants.purchasesReturn(returnNo, year),
      payload.toJson(),
      cancelToken: cancelToken,
    );
    return _map(data);
  }

  Future<void> deleteReturn(int returnNo, int year) async {
    await _delete(ApiConstants.purchasesReturn(returnNo, year));
  }

  Future<void> logReturnActivity(int returnNo, int year) async {
    await _post(ApiConstants.purchasesReturnActivity(returnNo, year), const {});
  }

  // ── التقارير ────────────────────────────────────────────

  Future<PurchaseReport> fetchReport({
    DateTime? fromDate,
    DateTime? toDate,
    String type = 'all',
    int? billType,
    int? storeNo,
    int? curNo,
    int? accNo,
    String? status,
    double? minAmount,
    double? maxAmount,
    CancelToken? cancelToken,
  }) async {
    final data = await _get(
      ApiConstants.purchasesReports,
      query: {
        if (fromDate != null) 'from_date': _date(fromDate),
        if (toDate != null) 'to_date': _date(toDate),
        'type': type,
        if (billType != null) 'bill_type': billType,
        if (storeNo != null) 'store_no': storeNo,
        if (curNo != null) 'cur_no': curNo,
        if (accNo != null) 'acc_no': accNo,
        if (status != null) 'status': status,
        if (minAmount != null) 'min_amount': minAmount,
        if (maxAmount != null) 'max_amount': maxAmount,
      },
      cancelToken: cancelToken,
    );

    return PurchaseReport.fromJson(_map(data));
  }

  Future<void> logReportActivity() async {
    await _post(ApiConstants.purchasesReportActivity, const {});
  }

  // ── helpers ─────────────────────────────────────────────

  /// غلاف GET يعيد `data` أو يرمي خطأ القسم
  /// GET wrapper returning `data`, or throwing the module's error.
  Future<dynamic> _get(
    String path, {
    Map<String, dynamic>? query,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await client.dio.get(
        path,
        queryParameters: query,
        cancelToken: cancelToken,
      );
      return _unwrap(response);
    } on DioException catch (e) {
      throw _error(e);
    }
  }

  Future<List<Map<String, dynamic>>> _getList(
    String path, {
    Map<String, dynamic>? query,
    CancelToken? cancelToken,
  }) async {
    final data = await _get(path, query: query, cancelToken: cancelToken);

    if (data is List) return _list(data);

    return const [];
  }

  Future<dynamic> _post(
    String path,
    Map<String, dynamic> body, {
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await client.dio.post(
        path,
        data: body,
        cancelToken: cancelToken,
      );
      return _unwrap(response);
    } on DioException catch (e) {
      throw _error(e);
    }
  }

  Future<dynamic> _put(
    String path,
    Map<String, dynamic> body, {
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await client.dio.put(
        path,
        data: body,
        cancelToken: cancelToken,
      );
      return _unwrap(response);
    } on DioException catch (e) {
      throw _error(e);
    }
  }

  Future<void> _delete(String path) async {
    try {
      await client.dio.delete(path);
    } on DioException catch (e) {
      throw _error(e);
    }
  }

  /// طلب قد يعود ملغياً — الإلغاء ليس خطأً بل صفحة فارغة
  /// A request that may be cancelled — cancellation is not an error but an empty page.
  Future<Response<dynamic>?> _raw(
    Future<Response<dynamic>> Function() call,
    CancelToken? cancelToken,
    PurchasePage<dynamic> fallback,
  ) async {
    try {
      return await call();
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) return null;
      throw _error(e);
    }
  }

  dynamic _unwrap(Response<dynamic> response) {
    final body = _body(response);

    if (body['success'] == true) return body['data'];

    throw PurchasesException(
      (body['message'] ?? 'تعذّر تنفيذ الطلب / The request failed.').toString(),
      errors: body['errors'] is Map ? _map(body['errors']) : const {},
    );
  }

  Map<String, dynamic> _body(Response<dynamic> response) {
    final data = response.data;
    if (data is Map) return _map(data);

    return const {};
  }

  PurchasesException _error(DioException e) {
    final data = e.response?.data;

    if (data is Map) {
      final body = _map(data);

      return PurchasesException(
        (body['message'] ?? e.message ?? 'تعذّر الاتصال بالخادم / The server is unreachable.').toString(),
        errors: body['errors'] is Map ? _map(body['errors']) : const {},
      );
    }

    return PurchasesException(e.message ?? 'تعذّر الاتصال بالخادم / The server is unreachable.');
  }

  Map<String, dynamic> _map(dynamic value) {
    if (value is Map) return value.cast<String, dynamic>();
    return const {};
  }

  List<Map<String, dynamic>> _list(dynamic value) {
    if (value is! List) return const [];
    return value.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
  }

  String _date(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
