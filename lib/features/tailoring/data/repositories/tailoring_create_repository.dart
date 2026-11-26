import 'package:dio/dio.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../models/tailoring_create_models.dart';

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
  Future<TailoringCreateReference> fetchReference({CancelToken? cancelToken}) async {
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
  Future<TailoringNextNumbers> fetchNextNumbers({CancelToken? cancelToken}) async {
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
          .map((e) => TailoringCustomerOption.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر بحث العملاء');
    }
  }

  /// أرقام العميل (الأساسية والتاريخية) / the customer's phones (core and historical).
  Future<List<String>> fetchPhones(int custNo, {CancelToken? cancelToken}) async {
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
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        ApiConstants.tailoringCreatePreviousModels(custNo),
        queryParameters: {
          if (all) 'scope': 'all',
          if (beneficiary != null && beneficiary.trim().isNotEmpty)
            'beneficiary': beneficiary.trim(),
        },
        cancelToken: cancelToken,
      );

      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw TailoringCreateException(
          (body['message'] ?? 'تعذّر جلب المقاسات السابقة').toString(),
        );
      }

      return (body['data'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => TailoringPreviousModelRef.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر جلب المقاسات السابقة');
    }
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
        queryParameters: {
          if (all) 'scope': 'all',
        },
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
          out[type] = list
              .whereType<Map>()
              .map((e) => TailoringWorkerOption.fromJson(
                    Map<String, dynamic>.from(e),
                    type: type,
                  ))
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
          .map((e) => TailoringFabricOption.fromJson(Map<String, dynamic>.from(e)))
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
          .map((e) => TailoringFabricVariant.fromJson(Map<String, dynamic>.from(e)))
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

  /// حفظ الفاتورة / save the bill.
  Future<TailoringCreateResult> saveBill(
    Map<String, dynamic> payload, {
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.post(
        ApiConstants.tailoringCreateBills,
        data: payload,
        cancelToken: cancelToken,
      );

      final body = resp.data as Map<String, dynamic>;
      if (body['success'] != true) {
        throw TailoringCreateException(
          (body['message'] ?? 'تعذّر حفظ الفاتورة').toString(),
          errors: _errorsOf(body),
        );
      }

      return TailoringCreateResult.fromJson(
        Map<String, dynamic>.from(body['data'] as Map? ?? const {}),
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _toException(e, 'تعذّر حفظ الفاتورة');
    }
  }

  // ── helpers ──────────────────────────────────────────────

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

  static TailoringCreateException _toException(DioException e, String fallback) {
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
      return const TailoringCreateException('تعذّر الوصول إلى الخادم — تحقّق من الاتصال');
    }

    return TailoringCreateException(fallback);
  }
}
