import 'package:dio/dio.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../models/sales_filter_options_model.dart';
import '../models/sales_form_models.dart';
import '../models/sales_invoice_detail_model.dart';
import '../models/sales_invoice_summary_model.dart';
import '../models/sales_report_model.dart';
import '../models/sales_return_model.dart';

/// خطأ قسم المبيعات / the sales feature error.
class SalesException implements Exception {
  final String message;

  /// أخطاء الحقول كما يعيدها الخادم (422) — مفتاح الحقل ⇒ نص عربي/إنجليزي.
  /// The field errors the server returns on 422 — field key ⇒ bilingual text.
  final Map<String, dynamic> errors;

  const SalesException(this.message, {this.errors = const {}});

  String get displayMessage => message;

  /// أول خطأ حقل معروض، إن وُجد / the first field error, when present.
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

/// مستودع قسم المبيعات — الوحيد الذي يلمس Dio؛ قراءة وكتابة تحت `sales/*`.
/// The sales repository — the only layer touching Dio; reads and writes over the `sales/*` routes.
///
/// كل مفتاح تنقل مركّب (رقم، سنة) لأن الرقم وحده غير فريد عبر السنوات.
/// Every navigation key is the composite (number, year) because the number alone is not unique.
class SalesRepository {
  final DioClient client;

  SalesRepository({required this.client});

  /// قائمة الفواتير: بحث وفلاتر (مدة/نوع/حالة سداد/مبلغ/نوع سداد/فرع/سنة) وفرز وتصفح.
  /// The invoice list: search, filters, sort and paging. Empty values are never sent.
  Future<SalesInvoicePage> fetchInvoices({
    String search = '',
    DateTime? fromDate,
    DateTime? toDate,
    int? billType,
    String? paymentStatus,
    String? paymentMethod,
    double? minAmount,
    double? maxAmount,
    int? branch,
    int? year,
    SalesInvoiceSortField sort = SalesInvoiceSortField.date,
    bool sortDesc = true,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        ApiConstants.salesInvoices,
        queryParameters: {
          if (search.trim().isNotEmpty) 'search': search.trim(),
          if (fromDate != null) 'from_date': _isoDate(fromDate),
          if (toDate != null) 'to_date': _isoDate(toDate),
          if (billType != null) 'bill_type': billType,
          if (paymentStatus != null && paymentStatus.isNotEmpty)
            'payment_status': paymentStatus,
          if (paymentMethod != null && paymentMethod.isNotEmpty)
            'payment_method': paymentMethod,
          if (minAmount != null) 'min_amount': minAmount,
          if (maxAmount != null) 'max_amount': maxAmount,
          if (branch != null) 'branch': branch,
          if (year != null) 'year': year,
          if (sort != SalesInvoiceSortField.date || !sortDesc) ...{
            'sort': sort.key,
            'dir': sortDesc ? 'desc' : 'asc',
          },
          'page': page,
          'limit': limit,
        },
        cancelToken: cancelToken,
      );

      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw SalesException(
          (body['message'] ?? 'تعذّر جلب فواتير المبيعات').toString(),
        );
      }

      final meta = (body['meta'] as Map?) ?? const {};
      final items = (body['data'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => SalesInvoiceSummary.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      return SalesInvoicePage(
        items: items,
        total: _asInt(meta['total']),
        page: _asInt(meta['page'], fallback: page),
        pages: _asInt(meta['pages']),
        limit: _asInt(meta['limit'], fallback: limit),
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر جلب فواتير المبيعات');
    }
  }

  /// خيارات فلترة الفواتير (facets) / the invoice filter facets.
  Future<SalesFilterOptions> fetchInvoiceFilterOptions({
    CancelToken? cancelToken,
  }) => _fetchFilters(ApiConstants.salesInvoiceFilters, cancelToken);

  /// فاتورة واحدة بهويتها المركّبة / one invoice by its composite identity.
  Future<SalesInvoiceDetail> fetchInvoice(
    int billNo,
    int year, {
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        ApiConstants.salesInvoice(billNo, year),
        cancelToken: cancelToken,
      );
      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw SalesException(
          (body['message'] ?? 'تعذّر جلب فاتورة المبيعات').toString(),
        );
      }
      return SalesInvoiceDetail.fromJson(
        Map<String, dynamic>.from(body['data'] as Map? ?? const {}),
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر جلب فاتورة المبيعات');
    }
  }

  /// قائمة المردودات / the returns list.
  Future<SalesReturnPage> fetchReturns({
    String search = '',
    DateTime? fromDate,
    DateTime? toDate,
    int? billType,
    double? minAmount,
    double? maxAmount,
    int? branch,
    int? year,
    SalesReturnSortField sort = SalesReturnSortField.date,
    bool sortDesc = true,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        ApiConstants.salesReturns,
        queryParameters: {
          if (search.trim().isNotEmpty) 'search': search.trim(),
          if (fromDate != null) 'from_date': _isoDate(fromDate),
          if (toDate != null) 'to_date': _isoDate(toDate),
          if (billType != null) 'bill_type': billType,
          if (minAmount != null) 'min_amount': minAmount,
          if (maxAmount != null) 'max_amount': maxAmount,
          if (branch != null) 'branch': branch,
          if (year != null) 'year': year,
          if (sort != SalesReturnSortField.date || !sortDesc) ...{
            'sort': sort.key,
            'dir': sortDesc ? 'desc' : 'asc',
          },
          'page': page,
          'limit': limit,
        },
        cancelToken: cancelToken,
      );

      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw SalesException(
          (body['message'] ?? 'تعذّر جلب مردودات المبيعات').toString(),
        );
      }

      final meta = (body['meta'] as Map?) ?? const {};
      final items = (body['data'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => SalesReturnSummary.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      return SalesReturnPage(
        items: items,
        total: _asInt(meta['total']),
        page: _asInt(meta['page'], fallback: page),
        pages: _asInt(meta['pages']),
        limit: _asInt(meta['limit'], fallback: limit),
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر جلب مردودات المبيعات');
    }
  }

  /// خيارات فلترة المردودات / the returns filter facets.
  Future<SalesFilterOptions> fetchReturnFilterOptions({
    CancelToken? cancelToken,
  }) => _fetchFilters(ApiConstants.salesReturnFilters, cancelToken);

  /// مردود واحد بهويته المركّبة / one return by its composite identity.
  Future<SalesReturnDetail> fetchReturn(
    int returnNo,
    int year, {
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        ApiConstants.salesReturn(returnNo, year),
        cancelToken: cancelToken,
      );
      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw SalesException(
          (body['message'] ?? 'تعذّر جلب مردود المبيعات').toString(),
        );
      }
      return SalesReturnDetail.fromJson(
        Map<String, dynamic>.from(body['data'] as Map? ?? const {}),
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر جلب مردود المبيعات');
    }
  }

  /// تقرير المبيعات التجميعي / the aggregate sales report.
  Future<SalesReport> fetchReport({
    DateTime? fromDate,
    DateTime? toDate,
    List<int> billTypes = const [],
    List<String> paymentStatuses = const [],
    String? paymentMethod,
    double? minAmount,
    double? maxAmount,
    List<int> mainGroups = const [],
    List<int> subGroups = const [],
    List<int> categories = const [],
    String periodType = 'monthly',
    int? branch,
    int? year,
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        ApiConstants.salesReports,
        queryParameters: {
          if (fromDate != null) 'from_date': _isoDate(fromDate),
          if (toDate != null) 'to_date': _isoDate(toDate),
          if (billTypes.isNotEmpty) 'bill_types': billTypes.join(','),
          if (paymentStatuses.isNotEmpty)
            'payment_statuses': paymentStatuses.join(','),
          if (paymentMethod != null && paymentMethod.isNotEmpty)
            'payment_method': paymentMethod,
          if (minAmount != null) 'min_amount': minAmount,
          if (maxAmount != null) 'max_amount': maxAmount,
          if (mainGroups.isNotEmpty) 'main_groups': mainGroups.join(','),
          if (subGroups.isNotEmpty) 'sub_groups': subGroups.join(','),
          if (categories.isNotEmpty) 'categories': categories.join(','),
          'period_type': periodType,
          if (branch != null) 'branch': branch,
          if (year != null) 'year': year,
        },
        cancelToken: cancelToken,
      );
      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw SalesException(
          (body['message'] ?? 'تعذّر إنشاء تقرير المبيعات').toString(),
        );
      }
      return SalesReport.fromJson(
        Map<String, dynamic>.from(body['data'] as Map? ?? const {}),
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر إنشاء تقرير المبيعات');
    }
  }

  /// تسجيل حدث طباعة/تصدير لفاتورة — لا يُفشل الإجراء عند فشله.
  /// Record a print/export event for an invoice — never fails the action.
  Future<bool> recordInvoiceActivity(
    int billNo,
    int year, {
    required String action,
  }) => _postActivity(ApiConstants.salesInvoiceActivity(billNo, year), action);

  Future<bool> recordReturnActivity(
    int returnNo,
    int year, {
    required String action,
  }) => _postActivity(ApiConstants.salesReturnActivity(returnNo, year), action);

  Future<bool> recordReportActivity({required String action}) =>
      _postActivity(ApiConstants.salesReportActivity, action);

  // ── المرحلة ب: المراجع والبحث والكتابة / phase B: references, lookups and writes ──

  /// مراجع النموذجين: الأنواع والحسابات الافتراضية والمخازن والعملات والفروع.
  /// Both forms' references: bill types, default accounts, stores, currencies and branches.
  Future<SalesReference> fetchReference({CancelToken? cancelToken}) async {
    try {
      final resp = await client.dio.get(
        ApiConstants.salesReference,
        cancelToken: cancelToken,
      );
      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw SalesException(
          (body['message'] ?? 'تعذّر جلب مراجع المبيعات').toString(),
        );
      }
      return SalesReference.fromJson(
        Map<String, dynamic>.from(body['data'] as Map? ?? const {}),
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر جلب مراجع المبيعات');
    }
  }

  /// بحث أصناف للنموذج (اسم أو رقم) / item lookup for the form (name or number).
  Future<List<SalesItemOption>> searchItems(
    String search, {
    int limit = 30,
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        ApiConstants.salesItems,
        queryParameters: {
          if (search.trim().isNotEmpty) 'search': search.trim(),
          'limit': limit,
        },
        cancelToken: cancelToken,
      );
      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw SalesException(
          (body['message'] ?? 'تعذّر جلب الأصناف').toString(),
        );
      }
      return (body['data'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => SalesItemOption.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر جلب الأصناف');
    }
  }

  /// بحث عملاء للنموذج (اسم أو رقم) / customer lookup for the form (name or number).
  Future<List<SalesCustomerOption>> searchCustomers(
    String search, {
    int limit = 30,
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        ApiConstants.salesCustomers,
        queryParameters: {
          if (search.trim().isNotEmpty) 'search': search.trim(),
          'limit': limit,
        },
        cancelToken: cancelToken,
      );
      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw SalesException(
          (body['message'] ?? 'تعذّر جلب العملاء').toString(),
        );
      }
      return (body['data'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => SalesCustomerOption.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر جلب العملاء');
    }
  }

  /// إنشاء فاتورة مبيعات — الخادم يرقّم ويُرحّل ويحسب المجاميع.
  /// Create a sales invoice — the server numbers it, posts it and recomputes totals.
  Future<SalesWriteResult> createInvoice(SalesWritePayload payload) =>
      _write(ApiConstants.salesInvoices, 'post', payload, 'تعذّر إنشاء فاتورة المبيعات');

  /// تعديل فاتورة قائمة بالهوية المركّبة / update an existing invoice by its composite key.
  Future<SalesWriteResult> updateInvoice(
    int billNo,
    int year,
    SalesWritePayload payload,
  ) =>
      _write(
        ApiConstants.salesInvoice(billNo, year),
        'put',
        payload,
        'تعذّر تعديل فاتورة المبيعات',
      );

  /// حذف فاتورة (فيزيائي على الخادم) / delete an invoice (physically, on the server).
  Future<void> deleteInvoice(int billNo, int year) => _delete(
        ApiConstants.salesInvoice(billNo, year),
        'تعذّر حذف فاتورة المبيعات',
      );

  /// إنشاء مردود مبيعات / create a sales return.
  Future<SalesWriteResult> createReturn(SalesWritePayload payload) =>
      _write(ApiConstants.salesReturns, 'post', payload, 'تعذّر إنشاء مردود المبيعات');

  /// تعديل مردود قائم / update an existing return.
  Future<SalesWriteResult> updateReturn(
    int returnNo,
    int year,
    SalesWritePayload payload,
  ) =>
      _write(
        ApiConstants.salesReturn(returnNo, year),
        'put',
        payload,
        'تعذّر تعديل مردود المبيعات',
      );

  /// حذف مردود / delete a return.
  Future<void> deleteReturn(int returnNo, int year) => _delete(
        ApiConstants.salesReturn(returnNo, year),
        'تعذّر حذف مردود المبيعات',
      );

  // ── helpers ──────────────────────────────────────────────

  /// طلب كتابة موحّد (POST/PUT) — يعيد هوية المستند المرحَّل أو يرمي [SalesException].
  /// A unified write request (POST/PUT) — returns the posted identity or throws.
  Future<SalesWriteResult> _write(
    String path,
    String method,
    SalesWritePayload payload,
    String fallback,
  ) async {
    try {
      final resp = method == 'put'
          ? await client.dio.put(path, data: payload.toJson())
          : await client.dio.post(path, data: payload.toJson());

      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw SalesException(
          (body['message'] ?? fallback).toString(),
          errors: _errorsOf(body),
        );
      }
      return SalesWriteResult.fromJson(
        Map<String, dynamic>.from(body['data'] as Map? ?? const {}),
      );
    } on DioException catch (e) {
      throw _toException(e, fallback);
    }
  }

  /// طلب حذف موحّد / a unified delete request.
  Future<void> _delete(String path, String fallback) async {
    try {
      final resp = await client.dio.delete(path);
      final body = resp.data;
      if (body is Map && body['success'] != true) {
        throw SalesException(
          (body['message'] ?? fallback).toString(),
          errors: _errorsOf(Map<String, dynamic>.from(body)),
        );
      }
    } on DioException catch (e) {
      throw _toException(e, fallback);
    }
  }

  static Map<String, dynamic> _errorsOf(Map<String, dynamic> body) {
    final raw = body['errors'];
    return raw is Map ? Map<String, dynamic>.from(raw) : const {};
  }

  Future<SalesFilterOptions> _fetchFilters(
    String path,
    CancelToken? cancelToken,
  ) async {
    try {
      final resp = await client.dio.get(path, cancelToken: cancelToken);
      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw SalesException(
          (body['message'] ?? 'تعذّر جلب خيارات الفلترة').toString(),
        );
      }
      return SalesFilterOptions.fromJson(
        Map<String, dynamic>.from(body['data'] as Map? ?? const {}),
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر جلب خيارات الفلترة');
    }
  }

  Future<bool> _postActivity(String path, String action) async {
    try {
      final resp = await client.dio.post(path, data: {'action': action});
      final body = resp.data;
      return body is Map && body['success'] == true;
    } catch (_) {
      // التدقيق لا يُفشل الطباعة أو التصدير — نفس قاعدة باقي شاشات التقارير.
      // Auditing never fails the print or export — the same rule as the other reports.
      return false;
    }
  }

  static String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static int _asInt(dynamic value, {int fallback = 0}) {
    if (value == null) return fallback;
    if (value is int) return value;
    if (value is double) return value.toInt();
    return int.tryParse(value.toString()) ?? fallback;
  }

  static SalesException _toException(DioException e, String fallback) {
    final data = e.response?.data;
    if (data is Map && data['message'] != null) {
      final map = Map<String, dynamic>.from(data);
      return SalesException(
        map['message'].toString(),
        errors: _errorsOf(map),
      );
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout) {
      return const SalesException(
        'انتهت مهلة الاتصال بالخادم — تحقّق من الشبكة وأعد المحاولة',
      );
    }
    if (e.type == DioExceptionType.connectionError) {
      return const SalesException('تعذّر الوصول إلى الخادم — تحقّق من الاتصال');
    }
    return SalesException(fallback);
  }
}
