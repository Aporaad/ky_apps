import 'package:dio/dio.dart';
import '../storage/secure_storage_service.dart';
import 'app_exception.dart';
import 'auth_interceptor.dart';

/// معالج وسيط مركزي للتعامل مع أخطاء الـ API — يقرر عبر التصنيف الموحد [AppException]
/// Centralized interceptor for API errors — decides through the unified [AppException]
/// classification.
class ErrorInterceptor extends Interceptor {
  final SecureStorageService _storage;
  final void Function()? onUnauthorized;
  final void Function(String message, RequestOptions requestOptions)? onNetworkError;

  ErrorInterceptor(
    this._storage, {
    this.onUnauthorized,
    this.onNetworkError,
  });

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    // التصنيف الموحد هو صاحب القرار: إلغاء / جلسة منتهية / شبكة مؤقتة / رفض خادمي
    // The unified classification decides: cancel / dead session / transient network /
    // server denial.
    final failure = AppException.from(err);

    switch (failure.category) {
      // 1. طلبات الإلغاء تسوّل بلا استثناءات: رد اصطناعي موحّد يفهمه المنقح
      // 1. Cancelled requests flow smoothly: one synthetic response the debugger understands.
      case AppFailureCategory.cancelled:
        return handler.resolve(
          Response(
            requestOptions: err.requestOptions,
            data: const <String, dynamic>{
              'success': false,
              'cancelled': true,
              'data': <dynamic>[],
              'meta': <String, dynamic>{},
            },
            statusCode: 200,
          ),
        );

      // 2. انتهاء الجلسة الحقيقي الوحيد (401 خارج مسارات الدخول وغير fallback):
      //    إبلاغ حالة المصادقة فقط، أو مسح التخزين حين لا يوجد مَن يُبلَّغ
      // 2. The only real session end (a 401 outside auth paths and not a fallback):
      //    notify the auth state, or clear storage when there is no one to notify.
      case AppFailureCategory.sessionExpired:
        final sentToken =
            err.requestOptions.extra[AuthInterceptor.tokenUsedAtRequestExtraKey];
        try {
          final currentToken = await _storage.getToken();
          final currentFingerprint =
              (currentToken == null || currentToken.isEmpty)
                  ? null
                  : AuthInterceptor.tokenFingerprint(currentToken);
          // الطلب بدأ قبل تبديل الجلسة أو بلا توكن بينما توجد الآن جلسة جديدة:
          // لا يجوز لرده المتأخر أن يفتح نافذة إعادة المصادقة على الرمز الجديد.
          // The request belongs to an older session, or went out without a token while a
          // fresh session now exists: its late 401 must not reopen re-auth on the new token.
          final staleRequest =
              sentToken is String
                  ? (currentFingerprint == null ||
                        sentToken != currentFingerprint)
                  : currentFingerprint != null;
          if (staleRequest) {
            return handler.next(err.copyWith(message: failure.message));
          }
        } catch (_) {
          // عند تعذر قراءة التخزين نرجع للسلوك الآمن المعتاد: 401 يطلب إعادة المصادقة.
        }
        if (onUnauthorized != null) {
          onUnauthorized!.call();
        } else {
          await _storage.clearAll();
        }
        return handler.next(err.copyWith(message: failure.message));

      // 3. الشبكة المؤقتة والرفض الخادمي يمرّان كما هما: لا جلسة ولا تخزين ولا إعادة
      //    كتابة — فشل الشبكة لا ينهي جلسة أبدًا ولا يلمس التخزين أبدًا (القاعدة الذهبية)
      // 3. Transient network and server denials pass untouched: no session, no storage,
      //    no rewrite — a network failure never ends a session nor touches storage
      //    (the golden rule).
      case AppFailureCategory.transientNetwork:
      case AppFailureCategory.serverRejection:
        if (onNetworkError != null &&
            !_isSilentBackgroundPath(err.requestOptions.path)) {
          onNetworkError!.call(failure.message, err.requestOptions);
        }
        return handler.next(err.copyWith(message: failure.message));
    }
  }

  static bool _isSilentBackgroundPath(String path) {
    final lower = path.toLowerCase();
    return lower.contains('/auth/me') ||
        lower.contains('/auth/permissions') ||
        lower.contains('/app-config');
  }
}
