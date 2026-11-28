/// نتيجة محاولة تسجيل الجهاز للمصادقة البيومترية
/// Outcome of one biometric enrollment attempt.
///
/// كان المستودع يعيد `bool`، فيتحول كل فشل — انتهاء مهلة الشبكة، أو رفض 409 لأن الجهاز
/// مرتبط بحساب آخر، أو 500 من الخادم — إلى رسالة واحدة «فشل تسجيل البصمة على السيرفر،
/// يرجى المحاولة لاحقاً». المستخدم يعيد المحاولة بلا نهاية لأن الرسالة لا تقول السبب.
/// The repository used to return a `bool`, collapsing every failure — a network timeout,
/// a 409 because the device belongs to another account, a 500 — into one misleading
/// "server failed, try later" line. This type keeps the cause and the server's own message.
enum BiometricEnrollmentFailure {
  /// نجح التسجيل
  /// Enrollment succeeded.
  none,

  /// الجهاز مسجّل لحساب آخر (409)
  /// The device token is already bound to another account (409).
  deviceBoundToAnotherUser,

  /// الجلسة منتهية (401) — المعترض المركزي أخرج المستخدم بالفعل
  /// The session ended (401); the central interceptor already signed the user out.
  sessionExpired,

  /// بيانات الطلب مرفوضة (422)
  /// The request payload was rejected (422).
  invalidRequest,

  /// تعذّر الوصول إلى الخادم: مهلة اتصال/انقطاع شبكة
  /// The server could not be reached: connect timeout or a dropped connection.
  network,

  /// الخادم ردّ بخطأ (5xx أو غلاف success=false)
  /// The server answered with an error (5xx, or a success=false envelope).
  server,

  /// فشل غير مصنَّف
  /// An unclassified failure.
  unexpected,
}

class BiometricEnrollmentResult {
  final bool success;
  final BiometricEnrollmentFailure failure;

  /// رسالة عربية جاهزة للعرض — من الخادم إن أرسل واحدة، وإلا نص افتراضي دقيق
  /// A display-ready Arabic message: the server's own when it sent one, otherwise an exact default.
  final String message;

  const BiometricEnrollmentResult.success()
      : success = true,
        failure = BiometricEnrollmentFailure.none,
        message = '';

  const BiometricEnrollmentResult.failed(
    this.failure,
    this.message,
  ) : success = false;

  /// هل يمكن إعادة المحاولة تلقائياً؟ الفشل الشبكي وحده عابر
  /// Is an automatic retry meaningful? Only a network failure is transient.
  bool get isTransient => failure == BiometricEnrollmentFailure.network;

  /// نصوص الرسائل الافتراضية — تُستخدم حين لا يرسل الخادم رسالة
  /// Default messages — used when the server sent none.
  static const String deviceBoundMessage =
      'هذا الجهاز مسجّل لمستخدم آخر. اطلب من الإدارة إلغاء ربط الجهاز من حساب المستخدم '
      'السابق ثم أعد المحاولة.';

  static const String sessionExpiredMessage =
      'انتهت صلاحية الجلسة. يرجى تسجيل الدخول من جديد ثم إعادة تفعيل البصمة.';

  static const String invalidRequestMessage =
      'بيانات الجهاز غير مكتملة، فلم يُسجَّل على السيرفر. يرجى إعادة المحاولة.';

  static const String networkMessage =
      'تعذّر الوصول إلى السيرفر (انتهت مهلة الاتصال). تحقّق من اتصال الجهاز بالشبكة '
      'ومن صحة عنوان الخادم في إعدادات API، ثم أعد المحاولة.';

  static const String unexpectedMessage =
      'تعذّر إكمال تسجيل البصمة على هذا الجهاز. يرجى المحاولة لاحقاً.';
}
