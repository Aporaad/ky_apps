import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../models/tailor_models.dart';

/// مستودع خط الإنتاج — الطبقة الوحيدة التي تلمس Dio
/// The production-line repository — the only layer allowed to touch Dio.
class TailorLineRepository {
  final DioClient client;

  TailorLineRepository({required this.client});

  /// مسار قائمة الفواتير حسب المحطة
  /// The invoice-list path for a station.
  String _invoicesPath(String section) => switch (section) {
    'approval' => '/production/approval/invoices',
    'to_tailor' => '/production/tailor-delivery/invoices',
    'from_tailor' => '/production/tailor-receipt/invoices',
    _ => throw ArgumentError('Unsupported production section: $section'),
  };

  String _piecesPath(String section, int ohid) => switch (section) {
    'approval' => '/production/approval/invoices/$ohid/pieces',
    'to_tailor' => '/production/tailor-delivery/invoices/$ohid/pieces',
    'from_tailor' => '/production/tailor-receipt/invoices/$ohid/pieces',
    _ => throw ArgumentError('Unsupported production section: $section'),
  };

  String _workersPath(String section) => switch (section) {
    'to_tailor' => '/production/tailor-delivery/tailors',
    'from_tailor' => '/production/tailor-receipt/tailors',
    _ => throw ArgumentError('Unsupported production section: $section'),
  };

  Future<TailorSummary> fetchSummary({CancelToken? cancelToken}) async {
    final envelope = await _get('/production/summary', cancelToken: cancelToken);
    final data = envelope['data'];

    return TailorSummary.fromJson(
      data is Map ? Map<String, dynamic>.from(data) : const {},
    );
  }

  Future<List<TailorWorker>> fetchWorkers(
    String section, {
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(_workersPath(section), cancelToken: cancelToken);
    return _list(envelope, TailorWorker.fromJson);
  }

  Future<TailorPage<TailorInvoice>> fetchInvoices(
    String section, {
    String search = '',
    int? workerNo,
    String kind = 'active',
    String status = 'unapproved',
    String classification = 'all',
    String sort = 'asc',
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      _invoicesPath(section),
      query: {
        if (search.trim().isNotEmpty) 'search': search.trim(),
        if (workerNo != null) 'tailor_no': workerNo,
        // الفلاتر الثلاث مدعومة خلفياً في الاعتماد والتسليم والاستلام
        // The three filters are supported server-side for approval, delivery and receipt.
        if (section == 'approval' || section == 'to_tailor' || section == 'from_tailor') ...{
          'status': status,
          'classification': classification,
          'sort': sort,
        },
        'page': page,
        'limit': limit,
      },
      cancelToken: cancelToken,
    );

    final data = envelope['data'];
    final meta = envelope['meta'];
    final items = data is List
        ? data
              .whereType<Map>()
              .map((row) => TailorInvoice.fromJson(Map<String, dynamic>.from(row)))
              .toList()
        : <TailorInvoice>[];

    return TailorPage<TailorInvoice>(
      items: items,
      total: _metaInt(meta, 'total'),
      page: _metaInt(meta, 'page', fallback: page),
      limit: _metaInt(meta, 'limit', fallback: limit),
      pages: _metaInt(meta, 'pages'),
    );
  }

  Future<List<TailorPiece>> fetchPieces(
    String section,
    int ohid, {
    int? workerNo,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      _piecesPath(section, ohid),
      query: {
        if (workerNo != null && section == 'from_tailor') 'tailor_no': workerNo,
      },
      cancelToken: cancelToken,
    );

    return _list(envelope, TailorPiece.fromJson);
  }

  Future<TailorActionResult> deliver({
    required int tailorNo,
    required List<Map<String, dynamic>> items,
    String? date,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _post(
      '/production/tailor-delivery/deliver',
      body: {
        'tailor_no': tailorNo,
        if (date != null && date.isNotEmpty) 'date': date,
        'items': items,
      },
      cancelToken: cancelToken,
    );

    return TailorActionResult.fromJson(_dataMap(envelope));
  }

  Future<TailorActionResult> receive({
    required int tailorNo,
    required String date,
    required List<Map<String, dynamic>> items,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _post(
      '/production/tailor-receipt/receive',
      body: {'tailor_no': tailorNo, 'date': date, 'items': items},
      cancelToken: cancelToken,
    );

    return TailorActionResult.fromJson(_dataMap(envelope));
  }

  Future<TailorActionResult> undoDelivery({
    required List<Map<String, dynamic>> items,
    String? reason,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _post(
      '/production/tailor-delivery/undo',
      body: {
        'items': items,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
      cancelToken: cancelToken,
    );

    return TailorActionResult.fromJson(_dataMap(envelope));
  }

  /// تحويل قطعة واحدة إلى خياط آخر دون تعديل سجل الحركات السابقة
  /// Transfer one fabric to another tailor without changing historical movements.
  Future<TailorActionResult> transferFabric({
    required int ohdid,
    required int newTailorNo,
    required String reason,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _post(
      '/production/tailor-transfer/transfer',
      body: {
        'ohdid': ohdid,
        'new_tailor_no': newTailorNo,
        'reason': reason.trim(),
      },
      cancelToken: cancelToken,
    );

    return TailorActionResult.fromJson(_dataMap(envelope));
  }

  Future<TailorActionResult> undoReceipt({
    required List<Map<String, dynamic>> items,
    String? reason,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _post(
      '/production/tailor-receipt/undo',
      body: {
        'items': items,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
      cancelToken: cancelToken,
    );

    return TailorActionResult.fromJson(_dataMap(envelope));
  }

  /// فلترة قائمة التسليم للقص — حالة وتصنيف وترتيب مثل شاشة الاعتماد
  /// Filter the delivery list — status/classification/sort like the approval screen.
  Future<TailorPage<TailorInvoice>> fetchDeliveryInvoices({
    String search = '',
    String status = 'all',
    String classification = 'all',
    String sort = 'asc',
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      '/production/tailor-delivery/invoices',
      query: {
        if (search.trim().isNotEmpty) 'search': search.trim(),
        'status': status,
        'classification': classification,
        'sort': sort,
        'page': page,
        'limit': limit,
      },
      cancelToken: cancelToken,
    );

    final data = envelope['data'];
    final meta = envelope['meta'];
    final items = data is List
        ? data
              .whereType<Map>()
              .map((row) => TailorInvoice.fromJson(Map<String, dynamic>.from(row)))
              .toList()
        : <TailorInvoice>[];

    return TailorPage<TailorInvoice>(
      items: items,
      total: _metaInt(meta, 'total'),
      page: _metaInt(meta, 'page', fallback: page),
      limit: _metaInt(meta, 'limit', fallback: limit),
      pages: _metaInt(meta, 'pages'),
    );
  }

  /// كشف الطلبات المسلمة للخياطين في فترة (CUTTING_TO_DET)
  /// Delivered-to-tailors report over a range (CUTTING_TO_DET).
  Future<List<TailorCutReportRow>> fetchCutReportDet(
    String from,
    String to, {
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      '/production/tailor-delivery/reports/det',
      query: {'from': from, 'to': to},
      cancelToken: cancelToken,
    );
    return _list(envelope, TailorCutReportRow.fromJson);
  }

  /// كشف الطلبات غير المنجزة حتى تاريخ (CUTTING_TO_UN)
  /// Unfinished-at-tailors report up to a date (CUTTING_TO_UN).
  Future<List<TailorCutReportRow>> fetchCutReportUn(
    String to, {
    int? tailorNo,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      '/production/tailor-delivery/reports/un',
      query: {
        'to': to,
        if (tailorNo != null) 'tailor_no': tailorNo,
      },
      cancelToken: cancelToken,
    );
    return _list(envelope, TailorCutReportRow.fromJson);
  }

  /// خلاص تسليم الخياطين حسب الموديل (CUTTING_TO_QTY / CUTTING_TO_QTY_ONE)
  /// Quantities per model (CUTTING_TO_QTY / CUTTING_TO_QTY_ONE).
  Future<List<TailorCutQtyRow>> fetchCutQtyReport(
    String from,
    String to, {
    int? tailorNo,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      '/production/tailor-delivery/reports/qty',
      query: {
        'from': from,
        'to': to,
        if (tailorNo != null) 'tailor_no': tailorNo,
      },
      cancelToken: cancelToken,
    );
    return _list(envelope, TailorCutQtyRow.fromJson);
  }

  /// الأقمشة الموزعة على خياط محدد مع حالة إلغاء التسليم
  /// Fabrics distributed to one tailor with the delivery-cancel state.
  Future<List<TailorDistributedFabric>> fetchDistributedFabrics(
    int tailorNo, {
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      '/production/tailor-delivery/distributed',
      query: {'tailor_no': tailorNo},
      cancelToken: cancelToken,
    );
    return _list(envelope, TailorDistributedFabric.fromJson);
  }

  /// الأقمشة المسلمة من خياط محدد — المستلمة من الخياط ولم تنتقل للمرحلة التالية
  /// Fabrics handed over by one tailor — received from cutting, not yet moved on.
  Future<List<TailorDistributedFabric>> fetchReceivedFabrics(
    int tailorNo, {
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      '/production/tailor-receipt/received',
      query: {'tailor_no': tailorNo},
      cancelToken: cancelToken,
    );
    return _list(envelope, TailorDistributedFabric.fromJson);
  }

  /// تسجيل طباعة الفاتورة في حقول الطباعة بجدول الفاتورة
  /// Record the bill print into the bill table's print fields.
  Future<void> recordPrinted(
    int billNo,
    int year, {
    CancelToken? cancelToken,
  }) async {
    await _post('/production/tailor-delivery/$billNo/$year/printed', body: const {}, cancelToken: cancelToken);
  }

  // ── تقارير الاستلام من الخياط (خمسة قوالب من ملفات RDF القديمة) ──
  // ── The receive-from-cut reports (five legacy RDF templates) ──

  /// كشف استلام كلي — الطلبات المسلمة من الخياطين في فترة (CUTTING_TO_DET)
  /// The global received report over a range (CUTTING_TO_DET).
  Future<List<TailorCutReportRow>> fetchCutReceiptReportDet(
    String from,
    String to, {
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      '/production/tailor-receipt/reports/det',
      query: {'from': from, 'to': to},
      cancelToken: cancelToken,
    );
    return _list(envelope, TailorCutReportRow.fromJson);
  }

  /// خلاصه استلام كلي — حسب الموديل للجميع (CUTTING_TO_QTY)
  /// The global received quantities per model (CUTTING_TO_QTY).
  Future<List<TailorCutQtyRow>> fetchCutReceiptQtyReport(
    String from,
    String to, {
    int? tailorNo,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      '/production/tailor-receipt/reports/qty',
      query: {
        'from': from,
        'to': to,
        if (tailorNo != null) 'tailor_no': tailorNo,
      },
      cancelToken: cancelToken,
    );
    return _list(envelope, TailorCutQtyRow.fromJson);
  }

  /// خلاص استلام لخياط واحد — رصيد مرحّل وحركات الفترة (CUTTING_FROM_QTY_ONE)
  /// One tailor's receipt summary with the carry-forward (CUTTING_FROM_QTY_ONE).
  Future<List<TailorCutQtyOneRow>> fetchCutReceiptQtyOneReport(
    String from,
    String to,
    int tailorNo, {
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      '/production/tailor-receipt/reports/qty-one',
      query: {'from': from, 'to': to, 'tailor_no': tailorNo},
      cancelToken: cancelToken,
    );
    return _list(envelope, TailorCutQtyOneRow.fromJson);
  }

  /// كشف المنجز — الطلبات المنجزة للخياطين في فترة (CUTTING_FROM_DONE_AMT)
  /// The finished-orders report over a range (CUTTING_FROM_DONE_AMT).
  Future<List<TailorCutReportRow>> fetchCutReceiptDoneReport(
    String from,
    String to, {
    int? tailorNo,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      '/production/tailor-receipt/reports/done',
      query: {
        'from': from,
        'to': to,
        if (tailorNo != null) 'tailor_no': tailorNo,
      },
      cancelToken: cancelToken,
    );
    return _list(envelope, TailorCutReportRow.fromJson);
  }

  /// كشف الغير منجَز — حتى تاريخ (CUTTING_TO_UN)
  /// The unfinished report up to a date (CUTTING_TO_UN).
  Future<List<TailorCutReportRow>> fetchCutReceiptUnReport(
    String to, {
    int? tailorNo,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      '/production/tailor-receipt/reports/un',
      query: {
        'to': to,
        if (tailorNo != null) 'tailor_no': tailorNo,
      },
      cancelToken: cancelToken,
    );
    return _list(envelope, TailorCutReportRow.fromJson);
  }

  Future<Map<String, dynamic>> _get(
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

      return _envelope(response.data);
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) rethrow;

      throw TailorApiException(
        _messageFrom(error.response?.data, 'تعذر الاتصال بخط الإنتاج'),
        statusCode: error.response?.statusCode,
        data: error.response?.data,
      );
    }
  }

  Future<Map<String, dynamic>> _post(
    String path, {
    required Map<String, dynamic> body,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await client.dio.post(
        path,
        data: body,
        cancelToken: cancelToken,
      );

      return _envelope(response.data);
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) rethrow;

      throw TailorApiException(
        _messageFrom(error.response?.data, 'تعذر تنفيذ العملية'),
        statusCode: error.response?.statusCode,
        data: error.response?.data,
      );
    }
  }

  Map<String, dynamic> _envelope(dynamic data) {
    if (data is Map && data['success'] == true) {
      return Map<String, dynamic>.from(data);
    }

    throw TailorApiException(
      _messageFrom(data, 'رد غير متوقع من الخادم'),
      data: data,
    );
  }

  Map<String, dynamic> _dataMap(Map<String, dynamic> envelope) {
    final data = envelope['data'];
    return data is Map ? Map<String, dynamic>.from(data) : const {};
  }

  List<T> _list<T>(
    Map<String, dynamic> envelope,
    T Function(Map<String, dynamic>) parser,
  ) {
    final data = envelope['data'];

    if (data is! List) return const [];

    return data
        .whereType<Map>()
        .map((row) => parser(Map<String, dynamic>.from(row)))
        .toList();
  }

  int _metaInt(dynamic meta, String key, {int fallback = 0}) {
    if (meta is! Map) return fallback;
    final value = meta[key];
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  String _messageFrom(dynamic data, String fallback) {
    if (data is Map) {
      final message = data['message'];
      if (message is String && message.trim().isNotEmpty) return message;
    }

    return fallback;
  }
}
