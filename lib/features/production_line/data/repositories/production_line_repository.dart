import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../models/production_models.dart';

/// مستودع خط الإنتاج — الطبقة الوحيدة التي تلمس Dio
/// The production-line repository — the only layer allowed to touch Dio.
class ProductionLineRepository {
  final DioClient client;

  ProductionLineRepository({required this.client});

  /// مسار قائمة الفواتير حسب المحطة
  /// The invoice-list path for a station.
  String _invoicesPath(String section) => switch (section) {
    'approval' => '/production/approval/invoices',
    'to_cut' => '/production/cut-delivery/invoices',
    'from_cut' => '/production/cut-receipt/invoices',
    _ => throw ArgumentError('Unsupported production section: $section'),
  };

  String _piecesPath(String section, int ohid) => switch (section) {
    'approval' => '/production/approval/invoices/$ohid/pieces',
    'to_cut' => '/production/cut-delivery/invoices/$ohid/pieces',
    'from_cut' => '/production/cut-receipt/invoices/$ohid/pieces',
    _ => throw ArgumentError('Unsupported production section: $section'),
  };

  String _workersPath(String section) => switch (section) {
    'to_cut' => '/production/cut-delivery/cutters',
    'from_cut' => '/production/cut-receipt/cutters',
    _ => throw ArgumentError('Unsupported production section: $section'),
  };

  Future<ProductionSummary> fetchSummary({CancelToken? cancelToken}) async {
    final envelope = await _get('/production/summary', cancelToken: cancelToken);
    final data = envelope['data'];

    return ProductionSummary.fromJson(
      data is Map ? Map<String, dynamic>.from(data) : const {},
    );
  }

  Future<List<ProductionWorker>> fetchWorkers(
    String section, {
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(_workersPath(section), cancelToken: cancelToken);
    return _list(envelope, ProductionWorker.fromJson);
  }

  Future<ProductionPage<ProductionInvoice>> fetchInvoices(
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
        if (workerNo != null) 'cutter_no': workerNo,
        // الفلاتر الثلاث مدعومة خلفياً في الاعتماد والتسليم والاستلام
        // The three filters are supported server-side for approval, delivery and receipt.
        if (section == 'approval' || section == 'to_cut' || section == 'from_cut') ...{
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
              .map((row) => ProductionInvoice.fromJson(Map<String, dynamic>.from(row)))
              .toList()
        : <ProductionInvoice>[];

    return ProductionPage<ProductionInvoice>(
      items: items,
      total: _metaInt(meta, 'total'),
      page: _metaInt(meta, 'page', fallback: page),
      limit: _metaInt(meta, 'limit', fallback: limit),
      pages: _metaInt(meta, 'pages'),
    );
  }

  Future<List<ProductionPiece>> fetchPieces(
    String section,
    int ohid, {
    int? workerNo,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      _piecesPath(section, ohid),
      query: {
        if (workerNo != null && section == 'from_cut') 'cutter_no': workerNo,
      },
      cancelToken: cancelToken,
    );

    return _list(envelope, ProductionPiece.fromJson);
  }

  Future<ProductionActionResult> approve({
    required List<Map<String, dynamic>> items,
    List<Map<String, dynamic>>? pieces,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _post(
      '/production/approval/approve',
      body: pieces != null ? {'pieces': pieces} : {'items': items},
      cancelToken: cancelToken,
    );

    return ProductionActionResult.fromJson(_dataMap(envelope));
  }

  Future<ProductionActionResult> unapprove({
    required List<Map<String, dynamic>> items,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _post(
      '/production/approval/unapprove',
      body: {'items': items},
      cancelToken: cancelToken,
    );

    return ProductionActionResult.fromJson(_dataMap(envelope));
  }

  Future<ProductionActionResult> deliver({
    required int cutterNo,
    required List<Map<String, dynamic>> items,
    String? date,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _post(
      '/production/cut-delivery/deliver',
      body: {
        'cutter_no': cutterNo,
        if (date != null && date.isNotEmpty) 'date': date,
        'items': items,
      },
      cancelToken: cancelToken,
    );

    return ProductionActionResult.fromJson(_dataMap(envelope));
  }

  Future<ProductionActionResult> receive({
    required int cutterNo,
    required String date,
    required List<Map<String, dynamic>> items,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _post(
      '/production/cut-receipt/receive',
      body: {'cutter_no': cutterNo, 'date': date, 'items': items},
      cancelToken: cancelToken,
    );

    return ProductionActionResult.fromJson(_dataMap(envelope));
  }

  Future<ProductionActionResult> undoDelivery({
    required List<Map<String, dynamic>> items,
    String? reason,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _post(
      '/production/cut-delivery/undo',
      body: {
        'items': items,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
      cancelToken: cancelToken,
    );

    return ProductionActionResult.fromJson(_dataMap(envelope));
  }

  /// تحويل قطعة واحدة إلى قصاص آخر دون تعديل سجل الحركات السابقة
  /// Transfer one fabric to another cutter without changing historical movements.
  Future<ProductionActionResult> transferFabric({
    required int ohdid,
    required int newCutterNo,
    required String reason,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _post(
      '/production/cut-transfer/transfer',
      body: {
        'ohdid': ohdid,
        'new_cutter_no': newCutterNo,
        'reason': reason.trim(),
      },
      cancelToken: cancelToken,
    );

    return ProductionActionResult.fromJson(_dataMap(envelope));
  }

  Future<ProductionActionResult> undoReceipt({
    required List<Map<String, dynamic>> items,
    String? reason,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _post(
      '/production/cut-receipt/undo',
      body: {
        'items': items,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
      cancelToken: cancelToken,
    );

    return ProductionActionResult.fromJson(_dataMap(envelope));
  }

  /// فلترة قائمة التسليم للقص — حالة وتصنيف وترتيب مثل شاشة الاعتماد
  /// Filter the delivery list — status/classification/sort like the approval screen.
  Future<ProductionPage<ProductionInvoice>> fetchDeliveryInvoices({
    String search = '',
    String status = 'all',
    String classification = 'all',
    String sort = 'asc',
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      '/production/cut-delivery/invoices',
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
              .map((row) => ProductionInvoice.fromJson(Map<String, dynamic>.from(row)))
              .toList()
        : <ProductionInvoice>[];

    return ProductionPage<ProductionInvoice>(
      items: items,
      total: _metaInt(meta, 'total'),
      page: _metaInt(meta, 'page', fallback: page),
      limit: _metaInt(meta, 'limit', fallback: limit),
      pages: _metaInt(meta, 'pages'),
    );
  }

  /// كشف الطلبات المسلمة للقصاصين في فترة (CUTTING_TO_DET)
  /// Delivered-to-cutters report over a range (CUTTING_TO_DET).
  Future<List<ProductionCutReportRow>> fetchCutReportDet(
    String from,
    String to, {
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      '/production/cut-delivery/reports/det',
      query: {'from': from, 'to': to},
      cancelToken: cancelToken,
    );
    return _list(envelope, ProductionCutReportRow.fromJson);
  }

  /// كشف الطلبات غير المنجزة حتى تاريخ (CUTTING_TO_UN)
  /// Unfinished-at-cutters report up to a date (CUTTING_TO_UN).
  Future<List<ProductionCutReportRow>> fetchCutReportUn(
    String to, {
    int? cutterNo,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      '/production/cut-delivery/reports/un',
      query: {
        'to': to,
        if (cutterNo != null) 'cutter_no': cutterNo,
      },
      cancelToken: cancelToken,
    );
    return _list(envelope, ProductionCutReportRow.fromJson);
  }

  /// خلاص تسليم القصاصين حسب الموديل (CUTTING_TO_QTY / CUTTING_TO_QTY_ONE)
  /// Quantities per model (CUTTING_TO_QTY / CUTTING_TO_QTY_ONE).
  Future<List<ProductionCutQtyRow>> fetchCutQtyReport(
    String from,
    String to, {
    int? cutterNo,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      '/production/cut-delivery/reports/qty',
      query: {
        'from': from,
        'to': to,
        if (cutterNo != null) 'cutter_no': cutterNo,
      },
      cancelToken: cancelToken,
    );
    return _list(envelope, ProductionCutQtyRow.fromJson);
  }

  /// الأقمشة الموزعة على قصاص محدد مع حالة إلغاء التسليم
  /// Fabrics distributed to one cutter with the delivery-cancel state.
  Future<List<ProductionDistributedFabric>> fetchDistributedFabrics(
    int cutterNo, {
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      '/production/cut-delivery/distributed',
      query: {'cutter_no': cutterNo},
      cancelToken: cancelToken,
    );
    return _list(envelope, ProductionDistributedFabric.fromJson);
  }

  /// الأقمشة المسلمة من قصاص محدد — المستلمة من القص ولم تنتقل للمرحلة التالية
  /// Fabrics handed over by one cutter — received from cutting, not yet moved on.
  Future<List<ProductionDistributedFabric>> fetchReceivedFabrics(
    int cutterNo, {
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      '/production/cut-receipt/received',
      query: {'cutter_no': cutterNo},
      cancelToken: cancelToken,
    );
    return _list(envelope, ProductionDistributedFabric.fromJson);
  }

  /// تسجيل طباعة الفاتورة في حقول الطباعة بجدول الفاتورة
  /// Record the bill print into the bill table's print fields.
  Future<void> recordPrinted(
    int billNo,
    int year, {
    CancelToken? cancelToken,
  }) async {
    await _post('/production/cut-delivery/$billNo/$year/printed', body: const {}, cancelToken: cancelToken);
  }

  // ── تقارير الاستلام من القص (خمسة قوالب من ملفات RDF القديمة) ──
  // ── The receive-from-cut reports (five legacy RDF templates) ──

  /// كشف استلام كلي — الطلبات المسلمة من القصاصين في فترة (CUTTING_TO_DET)
  /// The global received report over a range (CUTTING_TO_DET).
  Future<List<ProductionCutReportRow>> fetchCutReceiptReportDet(
    String from,
    String to, {
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      '/production/cut-receipt/reports/det',
      query: {'from': from, 'to': to},
      cancelToken: cancelToken,
    );
    return _list(envelope, ProductionCutReportRow.fromJson);
  }

  /// خلاصه استلام كلي — حسب الموديل للجميع (CUTTING_TO_QTY)
  /// The global received quantities per model (CUTTING_TO_QTY).
  Future<List<ProductionCutQtyRow>> fetchCutReceiptQtyReport(
    String from,
    String to, {
    int? cutterNo,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      '/production/cut-receipt/reports/qty',
      query: {
        'from': from,
        'to': to,
        if (cutterNo != null) 'cutter_no': cutterNo,
      },
      cancelToken: cancelToken,
    );
    return _list(envelope, ProductionCutQtyRow.fromJson);
  }

  /// خلاص استلام لقصاص واحد — رصيد مرحّل وحركات الفترة (CUTTING_FROM_QTY_ONE)
  /// One cutter's receipt summary with the carry-forward (CUTTING_FROM_QTY_ONE).
  Future<List<ProductionCutQtyOneRow>> fetchCutReceiptQtyOneReport(
    String from,
    String to,
    int cutterNo, {
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      '/production/cut-receipt/reports/qty-one',
      query: {'from': from, 'to': to, 'cutter_no': cutterNo},
      cancelToken: cancelToken,
    );
    return _list(envelope, ProductionCutQtyOneRow.fromJson);
  }

  /// كشف المنجز — الطلبات المنجزة للقصاصين في فترة (CUTTING_FROM_DONE_AMT)
  /// The finished-orders report over a range (CUTTING_FROM_DONE_AMT).
  Future<List<ProductionCutReportRow>> fetchCutReceiptDoneReport(
    String from,
    String to, {
    int? cutterNo,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      '/production/cut-receipt/reports/done',
      query: {
        'from': from,
        'to': to,
        if (cutterNo != null) 'cutter_no': cutterNo,
      },
      cancelToken: cancelToken,
    );
    return _list(envelope, ProductionCutReportRow.fromJson);
  }

  /// كشف الغير منجَز — حتى تاريخ (CUTTING_TO_UN)
  /// The unfinished report up to a date (CUTTING_TO_UN).
  Future<List<ProductionCutReportRow>> fetchCutReceiptUnReport(
    String to, {
    int? cutterNo,
    CancelToken? cancelToken,
  }) async {
    final envelope = await _get(
      '/production/cut-receipt/reports/un',
      query: {
        'to': to,
        if (cutterNo != null) 'cutter_no': cutterNo,
      },
      cancelToken: cancelToken,
    );
    return _list(envelope, ProductionCutReportRow.fromJson);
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

      throw ProductionApiException(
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

      throw ProductionApiException(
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

    throw ProductionApiException(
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
