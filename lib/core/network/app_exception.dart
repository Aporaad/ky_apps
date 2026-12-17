import 'package:dio/dio.dart';

/// تصنيفات فشل الطلبات — الأساس الموحد الذي تُبنى عليه قرارات معالجة الأخطاء كلها
/// Request-failure categories — the single foundation for every error-handling decision.
///
/// القاعدة الذهبية: فشل الشبكة لا يُنهي جلسة أبدًا ولا يلمس التخزين أبدًا؛ «لا أعرف
/// الجواب» (شبكة) ليس «الجواب: مرفوض» (401/403).
/// The golden rule: a network failure never ends a session and never touches storage;
/// «no answer» (network) is not «the answer: rejected» (401/403).
enum AppFailureCategory {
  /// شبكة مؤقتة: انقطاع أو مهلة — قابل لإعادة المحاولة، ولا يمس الجلسة ولا التخزين
  /// Transient network: a drop or timeout — retryable; touches neither session nor storage.
  transientNetwork,

  /// جلسة منتهية أو غير صالحة: 401 خارج مسارات الدخول وغير طلب fallback — تتطلب إعادة مصادقة
  /// Dead or invalid session: a 401 outside auth paths and not a fallback retry — needs re-auth.
  sessionExpired,

  /// خطأ فعل: رفض من الخادم (403/422/5xx…) أو رد غير متوقع — بلا مساس بالجلسة
  /// A real error: a server denial (403/422/5xx…) or an unexpected body — no session impact.
  serverRejection,

  /// إلغاء داخلي لطلب (CancelToken) — ليس خبرًا عن الشبكة ولا عن الجلسة
  /// An internal request cancellation (CancelToken) — news about neither network nor session.
  cancelled,
}

/// استثناء التطبيق الموحد: يغلّف [DioException] بتصنيف واضح ورسالة عربية جاهزة للعرض
/// The unified app exception: wraps a [DioException] with an explicit category and a
/// display-ready Arabic message.
///
/// المستودعات والمعترضات يقررون عبر [category] لا عبر تخمين نوع الخطأ، والرسائل
/// الثابتة تُكتب مرة واحدة هنا حتى لا تتباعد نصوص الواجهة.
/// Repositories and interceptors decide through [category] instead of guessing from the
/// error type; fixed messages live here once so UI texts never drift apart.
class AppException implements Exception {
  const AppException({
    required this.category,
    required this.message,
    this.statusCode,
    this.original,
  });

  /// التصنيف الذي يحدد السلوك: إعادة محاولة / إعادة مصادقة / خطأ فعل / لا شيء
  /// The category that decides behaviour: retry / re-authenticate / real error / nothing.
  final AppFailureCategory category;

  /// رسالة عربية جاهزة للعرض — ثابتة للشبكة والجلسة، ومستخرجة من مغلف الخادم للرفض
  /// A display-ready Arabic message — fixed for network/session, taken from the server
  /// envelope for denials.
  final String message;

  /// كود HTTP إن وُجد رد، و`null` لفشل الشبكة الصريح
  /// The HTTP status when a response existed, `null` for a bare network failure.
  final int? statusCode;

  /// الخطأ الأصلي للسجلات وللمستودعات التي تقرأ تفاصيل الرد منه
  /// The original error, for logs and for repositories that read response details from it.
  final DioException? original;

  /// هل يستحق إعادة محاولة تلقائية؟ الشبكة المؤقتة فقط
  /// Worth an automatic retry? Transient network only.
  bool get isRetryable => category == AppFailureCategory.transientNetwork;

  /// هل يتطلب إعادة مصادقة؟ — المسار الوحيد الذي يفتح نافذة إعادة الدخول
  /// Does it require re-authentication? — the only path that opens the re-auth dialog.
  bool get requiresReauthentication =>
      category == AppFailureCategory.sessionExpired;

  /// هل هو إلغاء داخلي؟ الإلغاء قرار داخلي لا خبر عنه عن الشبكة ولا الجلسة
  /// An internal cancellation? Cancelling is an internal decision, news about neither
  /// network nor session.
  bool get isCancellation => category == AppFailureCategory.cancelled;

  /// رسائل الفئات الثابتة — مصدر واحد حتى لا تتباعد نصوص الواجهة
  /// The fixed category messages — one source so UI texts never drift apart.
  static const String networkMessage =
      'لا يوجد اتصال بالخادم، تأكد من تشغيل الواي فاي أو الشبكة';
  static const String timeoutMessage =
      'انتهت مهلة الاتصال بالخادم، قد يكون الخادم بطيئاً أو الشبكة ضعيفة';
  static const String sessionExpiredMessage =
      'انتهت صلاحية الجلسة، يرجى إعادة تسجيل الدخول';
  static const String serverErrorMessage = 'حدث خطأ غير متوقع، حاول مرة أخرى';
  static const String cancelledMessage = 'تم إلغاء الطلب';

  /// تصنيف خطأ Dio إلى إحدى الفئات — المدخل الوحيد لكل قرارات المعالجة
  /// Classify a DioException into one category — the single entry point for handling
  /// decisions.
  factory AppException.from(DioException error) => classify(error);

  static AppException classify(DioException error) {
    // الإلغاء أولًا: قرار داخلي لا خبر عن الشبكة ولا الجلسة
    // Cancellation first: an internal decision, news about neither network nor session.
    if (error.type == DioExceptionType.cancel) {
      return const AppException(
        category: AppFailureCategory.cancelled,
        message: cancelledMessage,
      ).withOriginal(error);
    }

    // الشبكة المؤقتة: مهلة أو انقطاع أو فشل غير مصنف — قابل لإعادة المحاولة ولا يمس الجلسة
    // Transient network: timeout, drop, or an unclassified failure — retryable, no session
    // impact.
    if (isTransientNetwork(error)) {
      final isTimeout = error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout;
      return AppException(
        category: AppFailureCategory.transientNetwork,
        message: isTimeout ? timeoutMessage : networkMessage,
        statusCode: error.response?.statusCode,
        original: error,
      );
    }

    // 401 خارج مسارات الدخول وغير طلب fallback = انتهاء الجلسة الحقيقي الوحيد
    // A 401 outside auth paths and not a fallback retry = the only real session end.
    final statusCode = error.response?.statusCode;
    if (statusCode == 401 && _isSessionOwnedRequest(error.requestOptions)) {
      return AppException(
        category: AppFailureCategory.sessionExpired,
        message: sessionExpiredMessage,
        statusCode: statusCode,
        original: error,
      );
    }

    // كل ما تبقى: رفض خادمي أو رد غير متوقع — خطأ فعل بلا مساس بالجلسة، ورسالة الخادم
    // المغلفة أولاً إن وُجدت لأنها أوضح من نص «Unauthenticated» الخام
    // Everything left: a server denial or an unexpected body — a real error, no session
    // impact; the envelope's own message wins when present, because it beats the raw
    // «Unauthenticated» text.
    return AppException(
      category: AppFailureCategory.serverRejection,
      message: envelopeMessage(error.response?.data) ?? serverErrorMessage,
      statusCode: statusCode,
      original: error,
    );
  }

  /// هل الخطأ عابر يستحق إعادة المحاولة؟ — السياسة المعمّمة التي كانت `_isRetriable`
  /// معزولة داخل مستودع المصادقة؛ حسب النوع فقط قبل أي نظر لكود الرد
  /// Is the error transient enough to retry? — the generalized policy that used to live
  /// as `_isRetriable` inside the auth repository alone; by type alone, before any look
  /// at the status code.
  static bool isTransientNetwork(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
      case DioExceptionType.unknown:
      // مهلة تحويل البيانات (أضافها dio 5.11): مهلة كسواها فشل شبكة عابر
      // transformTimeout (added in dio 5.11): a timeout like its siblings, transient.
      case DioExceptionType.transformTimeout:
        return true;
      case DioExceptionType.cancel:
      case DioExceptionType.badCertificate:
      case DioExceptionType.badResponse:
        return false;
    }
  }

  /// هل الطلب مملوك للجلسة؟ 401 الخاص به يعني انتهاء الجلسة فعلاً
  /// Is the request session-owned? Its 401 really means the session ended.
  ///
  /// 401 من محاولة دخول (بيانات خاطئة) أو من fallback على رابط آخر ليس خبرًا عن
  /// الجلسة الحالية — نفس قاعدة `ErrorInterceptor` القديمة نُقلت إلى مصدر الحقيقة الموحد.
  /// A 401 from a sign-in attempt (bad credentials) or from another URL's fallback says
  /// nothing about the current session — the old `ErrorInterceptor` rule, moved into this
  /// single source of truth.
  static bool _isSessionOwnedRequest(RequestOptions options) {
    final isAuthAttempt = options.path.endsWith('/auth/login') ||
        options.path.endsWith('/auth/biometric/login');
    final isFallbackRetry = options.extra['api_fallback_retry'] == true;
    return !isAuthAttempt && !isFallbackRetry;
  }

  /// استخراج رسالة مغلف الخادم الموحد `{success, message, …}` إن وُجدت ولم تكن فارغة
  /// Extract the unified envelope's `{success, message, …}` message when present and
  /// non-empty.
  static String? envelopeMessage(Object? body) {
    if (body is Map && body['message'] is String) {
      final message = body['message'] as String;
      final trimmed = message.trim();
      if (trimmed.isNotEmpty) return trimmed;
    }
    return null;
  }

  /// إعادة البناء مع الخطأ الأصلي — يحفظ قابلية `const` لفرع الإلغاء
  /// Rebuild with the original error attached — keeps `const` usable for the cancel branch.
  AppException withOriginal(DioException error) => AppException(
        category: category,
        message: message,
        statusCode: statusCode,
        original: error,
      );

  @override
  String toString() =>
      'AppException(${category.name}, statusCode: $statusCode): $message';
}
