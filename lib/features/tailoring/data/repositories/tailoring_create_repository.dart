import 'package:dio/dio.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../models/cutting_bill_filter_options_model.dart';
import '../models/tailoring_create_models.dart';
import '../models/tailoring_edit_models.dart';

/// مستودع إنشاء فاتورة التفصيل — كل مسارات `tailoring/create/*` بصلاحية tailoring.create.
/// The cutting-bill creation repository — every `tailoring/create/*` route under
/// tailoring.create.
///
/// ── مسارات الإنشاء منفصلة عن العملاء/المخازن عمداً: المنتقي هنا يبحث عبر الخادم بصلاحية
///    tailoring.create وحدها، فلا يحتاج صانع الفاتورة منحاً أوسع (قرار الخطة R14).
/// ── The creation routes are deliberately separate: this picker searches through the server
///    under tailoring.create alone, so a creator needs no broader grants (plan risk R14).
///
/// ── الخطأ 409 يحمل بيانات العميل الموجود في `data.existing_customer` — يُفكَّك كي يعرضه
///    المنتقي ويقرر المستخدم استخدامه.
/// ── A 409 carries the existing customer in `data.existing_customer` — unpacked so the
///    picker can offer reusing it.
class TailoringCreateRepository {
  final DioClient client;

  TailoringCreateRepository({required this.client});

  /// مرجع الإنشاء الكامل / the full creation reference.
  Future<TailoringCreateReference> fetchReference({
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        ApiConstants.tailoringCreateReference,
        cancelToken: cancelToken,
      );

      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw TailoringCreateException(
          (body['message'] ?? 'تعذّر جلب مرجع الإنشاء').toString(),
        );
      }

      return TailoringCreateReference.fromJson(
        Map<String, dynamic>.from(body['data'] as Map? ?? const {}),
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر جلب مرجع الإنشاء');
    }
  }

  /// الأرقام التالية وحدها / the next numbers alone.
  Future<TailoringNextNumbers> fetchNextNumbers({
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        ApiConstants.tailoringCreateNextNumbers,
        cancelToken: cancelToken,
      );

      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw TailoringCreateException(
          (body['message'] ?? 'تعذّر جلب الأرقام التالية').toString(),
        );
      }

      return TailoringNextNumbers.fromJson(
        Map<String, dynamic>.from(body['data'] as Map? ?? const {}),
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر جلب الأرقام التالية');
    }
  }

  /// بحث العملاء عبر الخادم / customer search through the server.
  Future<List<TailoringCustomerOption>> searchCustomers(
    String search, {
    int limit = 30,
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        ApiConstants.tailoringCreateCustomers,
        queryParameters: {
          if (search.trim().isNotEmpty) 'search': search.trim(),
          'limit': limit,
        },
        cancelToken: cancelToken,
      );

      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw TailoringCreateException(
          (body['message'] ?? 'تعذّر بحث العملاء').toString(),
        );
      }

      return (body['data'] as List? ?? const [])
          .whereType<Map>()
          .map(
            (e) =>
                TailoringCustomerOption.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر بحث العملاء');
    }
  }

  /// أرقام العميل (الأساسية والتاريخية) / the customer's phones (core and historical).
  Future<List<String>> fetchPhones(
    int custNo, {
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        ApiConstants.tailoringCreateCustomerPhones(custNo),
        cancelToken: cancelToken,
      );

      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw TailoringCreateException(
          (body['message'] ?? 'تعذّر جلب أرقام العميل').toString(),
        );
      }

      final data = Map<String, dynamic>.from(body['data'] as Map? ?? const {});
      return (data['phones'] as List? ?? const [])
          .whereType<String>()
          .where((p) => p.trim().isNotEmpty)
          .toList();
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر جلب أرقام العميل');
    }
  }

  /// المقاسات السابقة للعميل، أو كل مقاسات النظام بـ all=true، أو مقاسات مستفيد
  /// باسمه بـ beneficiary (عبر كل العملاء).
  /// The customer's previous models, or every model in the system with all=true, or one
  /// beneficiary's models by name (across all customers).
  Future<List<TailoringPreviousModelRef>> fetchPreviousModels(
    int custNo, {
    bool all = false,
    String? beneficiary,
    String? search,
    CancelToken? cancelToken,
  }) async {
    final page = await fetchPreviousModelsPage(
      custNo,
      all: all,
      beneficiary: beneficiary,
      search: search,
      page: 1,
      limit: 30,
      cancelToken: cancelToken,
    );
    return page.items;
  }

  /// تحميل صفحة من المقاسات السابقة مع إمكانية متابعة النتائج.
  /// Fetch one page of previous models so the caller can load more incrementally.
  Future<TailoringPreviousModelsPage> fetchPreviousModelsPage(
    int custNo, {
    bool all = false,
    String? beneficiary,
    String? search,
    int page = 1,
    int limit = 30,
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        ApiConstants.tailoringCreatePreviousModels(custNo),
        queryParameters: {
          if (all) 'scope': 'all',
          if (beneficiary != null && beneficiary.trim().isNotEmpty)
            'beneficiary': beneficiary.trim(),
          // البحث الحرفي يمرّ على كل النظام — أي عميل أو مستفيد
          // The free-text search sweeps the whole system — any customer or beneficiary.
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
          'page': page,
          'limit': limit,
        },
        cancelToken: cancelToken,
      );

      final body = _responseBodyOrThrow(
        resp.data,
        'تعذّر الاتصال بخادم المقاسات — تحقّق من تشغيل الخادم والشبكة',
      );
      if (body['success'] != true) {
        throw TailoringCreateException(
          (body['message'] ?? 'تعذّر جلب المقاسات السابقة').toString(),
        );
      }

      final items = (body['data'] as List? ?? const [])
          .whereType<Map>()
          .map(
            (e) => TailoringPreviousModelRef.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList();
      final meta = Map<String, dynamic>.from(body['meta'] as Map? ?? const {});

      return TailoringPreviousModelsPage(
        items: items,
        page: _intValue(meta['page']) ?? page,
        limit: _intValue(meta['limit']) ?? limit,
        hasMore: meta['has_more'] == true || meta['has_more'] == 1,
        scope: (meta['scope'] ?? (all ? 'all' : 'customer')).toString(),
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر جلب المقاسات السابقة');
    }
  }

  static int? _intValue(Object? value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '');
  }

  static Map<String, dynamic> _responseBodyOrThrow(
    Object? data,
    String message,
  ) {
    if (data is Map) return Map<String, dynamic>.from(data);
    throw TailoringCreateException(message);
  }

  /// تفصيل موديل سابق / one previous model in full.
  Future<TailoringPreviousModelDetail> fetchPreviousModel(
    int custNo,
    int billNo,
    int year,
    int seqNo, {
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        ApiConstants.tailoringCreatePreviousModel(custNo, billNo, year, seqNo),
        cancelToken: cancelToken,
      );

      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw TailoringCreateException(
          (body['message'] ?? 'تعذّر جلب تفصيل الموديل السابق').toString(),
        );
      }

      return TailoringPreviousModelDetail.fromJson(
        Map<String, dynamic>.from(body['data'] as Map? ?? const {}),
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر جلب تفصيل الموديل السابق');
    }
  }

  /// مستفيدو العميل السابقون — أو كل مستفيدي النظام بـ scope=all.
  /// The customer's previous beneficiaries — or every beneficiary with scope=all.
  Future<List<String>> fetchBeneficiaries(
    int custNo, {
    bool all = false,
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        ApiConstants.tailoringCreateBeneficiaries(custNo),
        queryParameters: {if (all) 'scope': 'all'},
        cancelToken: cancelToken,
      );

      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw TailoringCreateException(
          (body['message'] ?? 'تعذّر جلب المستفيدين').toString(),
        );
      }

      return (body['data'] as List? ?? const [])
          .whereType<String>()
          .where((b) => b.trim().isNotEmpty)
          .toList();
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر جلب المستفيدين');
    }
  }

  /// العاملون الثلاثة بحساباتهم / the three worker kinds with their ledgers.
  Future<Map<String, List<TailoringWorkerOption>>> fetchWorkers({
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        ApiConstants.tailoringCreateWorkers,
        cancelToken: cancelToken,
      );

      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw TailoringCreateException(
          (body['message'] ?? 'تعذّر جلب العاملين').toString(),
        );
      }

      final data = Map<String, dynamic>.from(body['data'] as Map? ?? const {});
      final out = <String, List<TailoringWorkerOption>>{};

      data.forEach((type, list) {
        if (list is List) {
          out[type] =
              list
                  .whereType<Map>()
                  .map(
                    (e) => TailoringWorkerOption.fromJson(
                      Map<String, dynamic>.from(e),
                      type: type,
                    ),
                  )
                  .toList();
        }
      });

      return out;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر جلب العاملين');
    }
  }

  /// الأقمشة الرئيسية المتوفرة / the available main fabrics.
  Future<List<TailoringFabricOption>> searchFabrics(
    String search, {
    int limit = 30,
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        ApiConstants.tailoringCreateFabrics,
        queryParameters: {
          if (search.trim().isNotEmpty) 'search': search.trim(),
          'limit': limit,
        },
        cancelToken: cancelToken,
      );

      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw TailoringCreateException(
          (body['message'] ?? 'تعذّر جلب الأقمشة').toString(),
        );
      }

      return (body['data'] as List? ?? const [])
          .whereType<Map>()
          .map(
            (e) => TailoringFabricOption.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر جلب الأقمشة');
    }
  }

  /// الأقمشة الفرعية المتوفرة / the available fabric variants.
  Future<List<TailoringFabricVariant>> fetchFabricVariants(
    int sanfNo, {
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        ApiConstants.tailoringCreateFabricVariants(sanfNo),
        cancelToken: cancelToken,
      );

      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw TailoringCreateException(
          (body['message'] ?? 'تعذّر جلب الأقمشة الفرعية').toString(),
        );
      }

      return (body['data'] as List? ?? const [])
          .whereType<Map>()
          .map(
            (e) =>
                TailoringFabricVariant.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر جلب الأقمشة الفرعية');
    }
  }

  /// اقتباس قطعة / quote one piece.
  Future<TailoringClothQuote> quotePiece(
    Map<String, dynamic> payload, {
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.post(
        ApiConstants.tailoringCreateQuote,
        data: payload,
        cancelToken: cancelToken,
      );

      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw TailoringCreateException(
          (body['message'] ?? 'تعذّر حساب الاقتباس').toString(),
          errors: _errorsOf(body),
        );
      }

      return TailoringClothQuote.fromJson(
        Map<String, dynamic>.from(body['data'] as Map? ?? const {}),
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر حساب الاقتباس');
    }
  }

  /// مهلة حفظ الفاتورة — أطول من المهلة العامة (15 ثانية) لأن الحفظ معاملة ثقيلة عبر LAN
  /// Dedicated bill-save timeout — longer than the 15 s default because saving is a heavy LAN transaction.
  static const Duration saveReceiveTimeout = Duration(seconds: 60);
  static const Duration saveSendTimeout = Duration(seconds: 30);

  /// حفظ الفاتورة مع حماية التكرار (`X-Client-Request-Id`) ومهلة استقبال 60 ثانية.
  /// Save the bill with idempotency (`X-Client-Request-Id`) and a 60 s receive timeout.
  Future<TailoringCreateResult> saveBill(
    Map<String, dynamic> payload, {
    String? clientRequestId,
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.post(
        ApiConstants.tailoringCreateBills,
        data: payload,
        cancelToken: cancelToken,
        options: Options(
          receiveTimeout: saveReceiveTimeout,
          sendTimeout: saveSendTimeout,
          headers: {
            if (clientRequestId != null && clientRequestId.isNotEmpty)
              'X-Client-Request-Id': clientRequestId,
          },
        ),
      );

      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw TailoringCreateException(
          (body['message'] ?? 'تعذّر حفظ الفاتورة').toString(),
          errors: _errorsOf(body),
          statusCode: resp.statusCode,
        );
      }

      return TailoringCreateResult.fromJson(
        Map<String, dynamic>.from(body['data'] as Map? ?? const {}),
        duplicate: body['duplicate'] == true,
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toSaveException(e);
    }
  }

  /// الاستعلام عن حالة حفظ الفاتورة بمعرّف الطلب — نهاية الغموض بعد انقطاع الشبكة.
  /// Query the bill save status by client request id — resolves ambiguity after a network drop.
  Future<TailoringBillSaveStatus> checkBillSaveStatus(
    String clientRequestId, {
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        ApiConstants.tailoringCreateBillStatus(clientRequestId),
        cancelToken: cancelToken,
      );
      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw TailoringCreateException(
          (body['message'] ?? 'تعذّر التحقق من حالة الحفظ').toString(),
          statusCode: resp.statusCode,
        );
      }
      return TailoringBillSaveStatus.fromJson(body);
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر التحقق من حالة الحفظ');
    }
  }

  /// قائمة فواتير التعديل من الجداول الأساسية.
  /// Edit invoices from base tables, including those absent from the cutting view.
  Future<TailoringEditPage> fetchEditBills({
    String search = '',
    DateTime? fromDate,
    DateTime? toDate,
    int? year,
    int? billKind,
    String? delivery,
    int? stage,
    String? payment,
    bool? urgent,
    int? branch,
    String sort = 'date',
    bool sortDesc = true,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        ApiConstants.tailoringEditBills,
        queryParameters: {
          if (search.trim().isNotEmpty) 'search': search.trim(),
          if (fromDate != null) 'from_date': _isoDate(fromDate),
          if (toDate != null) 'to_date': _isoDate(toDate),
          if (year != null) 'year': year,
          if (billKind != null) 'bill_kind': billKind,
          if (delivery != null && delivery.isNotEmpty) 'delivery': delivery,
          if (stage != null) 'stage': stage,
          if (payment != null && payment.isNotEmpty) 'payment': payment,
          if (urgent != null) 'urgent': urgent ? '1' : '0',
          if (branch != null) 'branch': branch,
          'sort': sort,
          'dir': sortDesc ? 'desc' : 'asc',
          'page': page,
          'limit': limit,
        },
        cancelToken: cancelToken,
      );
      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw TailoringCreateException(
          (body['message'] ?? 'تعذّر جلب فواتير التعديل').toString(),
        );
      }
      return TailoringEditPage.fromJson(body);
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر جلب فواتير التعديل');
    }
  }

  /// خيارات فلاتر قائمة التعديل.
  /// Edit-list filter options.
  Future<CuttingBillFilterOptions> fetchEditFilters({
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        ApiConstants.tailoringEditFilters,
        cancelToken: cancelToken,
      );
      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw TailoringCreateException(
          (body['message'] ?? 'تعذّر جلب فلاتر التعديل').toString(),
        );
      }
      return CuttingBillFilterOptions.fromJson(
        Map<String, dynamic>.from(body['data'] as Map? ?? const {}),
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر جلب فلاتر التعديل');
    }
  }

  /// لقطة فاتورة واحدة للتعديل.
  /// One invoice edit snapshot.
  Future<TailoringEditSnapshot> fetchEditSnapshot(
    int billNo,
    int year, {
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        ApiConstants.tailoringEditBill(billNo, year),
        cancelToken: cancelToken,
      );
      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw TailoringCreateException(
          (body['message'] ?? 'تعذّر جلب لقطة التعديل').toString(),
          statusCode: resp.statusCode,
        );
      }
      return TailoringEditSnapshot.fromJson(
        Map<String, dynamic>.from(body['data'] as Map? ?? const {}),
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر جلب لقطة التعديل');
    }
  }

  /// تعديل كامل قبل «تسليم للقص».
  /// Full edit before cutting handover.
  Future<TailoringEditSnapshot> updateBillFull(
    int billNo,
    int year,
    Map<String, dynamic> payload, {
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.put(
        ApiConstants.tailoringEditBill(billNo, year),
        data: payload,
        cancelToken: cancelToken,
      );
      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw TailoringCreateException(
          (body['message'] ?? 'تعذّر تعديل الفاتورة').toString(),
          errors: _errorsOf(body),
          statusCode: resp.statusCode,
        );
      }
      return TailoringEditSnapshot.fromJson(
        Map<String, dynamic>.from(body['data'] as Map? ?? const {}),
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر تعديل الفاتورة');
    }
  }

  /// تعديل مالي وآمن في جميع المراحل.
  /// Financial and safe edit in every workflow stage.
  Future<TailoringEditSnapshot> patchBillFinancial(
    int billNo,
    int year,
    Map<String, dynamic> payload, {
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.patch(
        ApiConstants.tailoringEditBill(billNo, year),
        data: payload,
        cancelToken: cancelToken,
      );
      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw TailoringCreateException(
          (body['message'] ?? 'تعذّر تعديل الحقول المالية').toString(),
          errors: _errorsOf(body),
          statusCode: resp.statusCode,
        );
      }
      return TailoringEditSnapshot.fromJson(
        Map<String, dynamic>.from(body['data'] as Map? ?? const {}),
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر تعديل الحقول المالية');
    }
  }

  /// مرجع العملات والحسابات للتعديل المالي.
  /// Currency and account reference for financial editing.
  Future<TailoringCurrencyReference> fetchCurrencyReference({
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        ApiConstants.tailoringEditCurrencyReference,
        cancelToken: cancelToken,
      );
      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw TailoringCreateException(
          (body['message'] ?? 'تعذّر جلب مرجع التعديل المالي').toString(),
        );
      }
      return TailoringCurrencyReference.fromJson(
        Map<String, dynamic>.from(body['data'] as Map? ?? const {}),
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر جلب مرجع التعديل المالي');
    }
  }

  // ── helpers ──────────────────────────────────────────────

  static String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static Map<String, dynamic> _errorsOf(Map<String, dynamic> body) {
    final raw = body['errors'];
    final out =
        raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};

    // الـ409 يحمل بيانات العميل الموجود في `data` — تُحمل مع الأخطاء كي يعرضها المنتقي
    // A 409 carries the existing customer in `data` — loaded with the errors for the picker.
    if (body['data'] != null) {
      out['data'] = body['data'];
    }

    return out;
  }

  static TailoringCreateException _toException(
    DioException e,
    String fallback,
  ) {
    final data = e.response?.data;

    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      if (map['message'] != null) {
        return TailoringCreateException(
          map['message'].toString(),
          errors: _errorsOf(map),
          statusCode: e.response?.statusCode,
        );
      }
    }

    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout) {
      return const TailoringCreateException(
        'انتهت مهلة الاتصال بالخادم — تحقّق من الشبكة وأعد المحاولة',
      );
    }

    if (e.type == DioExceptionType.connectionError) {
      return const TailoringCreateException(
        'تعذّر الوصول إلى الخادم — تحقّق من الاتصال',
      );
    }

    return TailoringCreateException(fallback);
  }

  /// تصنيف أخطاء حفظ الفاتورة صراحةً — لا رسالة تحث على إعادة الحفظ قبل جواب نقطة الحالة.
  /// Explicit classification of bill-save errors — never urges a resend before the status check answers.
  static TailoringCreateException _toSaveException(DioException e) {
    final status = e.response?.statusCode;
    final data = e.response?.data;

    if (status == 403) {
      final serverMsg =
          data is Map && data['message'] != null
              ? data['message'].toString()
              : null;
      return TailoringCreateException(
        serverMsg ?? 'لا تملك صلاحية إنشاء فاتورة تفصيل',
        statusCode: 403,
      );
    }

    if (status == 422) {
      final map = data is Map ? Map<String, dynamic>.from(data) : const <String, dynamic>{};
      return TailoringCreateException(
        (map['message'] ?? 'بيانات الفاتورة غير صالحة').toString(),
        errors: _errorsOf(map),
        statusCode: 422,
      );
    }

    if (status != null && status >= 500) {
      return TailoringCreateException(
        'خطأ في الخادم — لم يُحفظ شيء. يمكنك إعادة المحاولة بأمان.',
        statusCode: status,
      );
    }

    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.unknown) {
      return const TailoringCreateException(
        'انقطع الاتصال أثناء الحفظ — قد تكون الفاتورة محفوظة. لا تُعِد الحفظ الآن.',
        isAmbiguousNetworkError: true,
      );
    }

    return const TailoringCreateException(
      'تعذّر تأكيد نتيجة الحفظ — تحقّق من حالة الفاتورة أولاً.',
      isAmbiguousNetworkError: true,
    );
  }
}
