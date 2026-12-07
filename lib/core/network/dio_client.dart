import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../storage/secure_storage_service.dart';
import 'auth_interceptor.dart';
import 'error_interceptor.dart';

/// عميل Dio المركزي الموحد لإدارة جميع طلبات الشبكة
/// Centralized Dio client for managing network requests
class DioClient {
  late final Dio dio;
  final SecureStorageService storage;
  final void Function()? onUnauthorized;

  /// بلّغ بموعد انتهاء الجلسة القادم في ترويسة `X-Session-Expires-At`
  /// Reports the deadline carried by the server's `X-Session-Expires-At` header.
  ///
  /// الموعد يتجدد انزلاقياً عند كل طلب، فلا يعرفه الجهاز إلا من الرد نفسه؛ يمرّ إلى حارس الموعد
  /// المحلي في `AuthNotifier` ليُخرج المستخدم حين ينتهي دون انتظار طلب جديد.
  /// The deadline slides on every request, so the device only learns it from a response; it feeds
  /// AuthNotifier's local watchdog, which can then evict the user without waiting for another call.
  final void Function(String deadline, String? serverNow)? onSessionDeadline;
  bool _useLocalUrl = false;
  String _localUrl = ApiConstants.defaultLocalApiUrl;
  String _internetUrl = ApiConstants.defaultInternetApiUrl;

  DioClient({
    required this.storage,
    this.onUnauthorized,
    this.onSessionDeadline,
    String? baseUrl,
  }) {
    final initialUrl = (baseUrl != null && baseUrl.isNotEmpty)
        ? baseUrl
        : ApiConstants.defaultBaseUrl;

    dio = Dio(
      BaseOptions(
        baseUrl: initialUrl,
        connectTimeout: ApiConstants.connectTimeout,
        receiveTimeout: ApiConstants.receiveTimeout,
        headers: {
          'Accept': 'application/json',
        },
      ),
    );

    // نُعيّن Content-Type فقط للطلبات التي تحمل جسماً (POST/PUT/PATCH…)؛ طلبات GET
    // بلا جسم تبقى "بسيطة" وفق CORS فلا تثير طلب_preflight (OPTIONS) على الويب.
    // Set Content-Type only for requests that actually carry a body; body-less GETs
    // stay CORS-simple and never trigger a preflight (OPTIONS) round-trip on the web.
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final method = options.method.toUpperCase();
          final hasBody =
              options.data != null && method != 'GET' && method != 'HEAD';
          if (hasBody &&
              options.headers[Headers.contentTypeHeader] == null) {
            options.headers[Headers.contentTypeHeader] =
                Headers.jsonContentType;
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final isNetworkFailure = error.type == DioExceptionType.connectionError ||
              error.type == DioExceptionType.connectionTimeout ||
              error.type == DioExceptionType.receiveTimeout;
          final alreadyRetried = error.requestOptions.extra['api_fallback_retry'] == true;
          // لا نخلط هوية الفرع: app-config يجب أن يأتي من الرابط المختار فقط.
          // Never mix branch branding: app-config must come from the selected URL only.
          final isAppConfigRequest =
              error.requestOptions.path == ApiConstants.appConfig;
          if (_useLocalUrl &&
              isNetworkFailure &&
              !alreadyRetried &&
              !isAppConfigRequest) {
            final retryOptions = error.requestOptions.copyWith(
              baseUrl: _internetUrl,
              extra: {...error.requestOptions.extra, 'api_fallback_retry': true},
            );
            try {
              handler.resolve(await dio.fetch(retryOptions));
              return;
            } on DioException catch (retryError) {
              handler.next(retryError);
              return;
            }
          }
          handler.next(error);
        },
      ),
    );

    dio.interceptors.addAll([
      AuthInterceptor(storage, onSessionDeadline: onSessionDeadline),
      ErrorInterceptor(storage, onUnauthorized: onUnauthorized),
      LogInterceptor(
        requestBody: true,
        responseBody: true,
        error: true,
        requestHeader: false,
        responseHeader: false,
      ),
    ]);
  }

  /// الحصول على الرابط الأساسي الحالي
  String get baseUrl => dio.options.baseUrl;

  /// تحديث رابط الخادم فورياً في الـ Dio
  void updateBaseUrl(String newUrl) {
    dio.options.baseUrl = newUrl.trim();
  }

  bool get useLocalUrl => _useLocalUrl;
  String get localUrl => _localUrl;
  String get internetUrl => _internetUrl;

  void setConnectionUrls({required String local, required String internet}) {
    _localUrl = local.trim();
    _internetUrl = internet.trim();
    updateBaseUrl(_useLocalUrl ? _localUrl : _internetUrl);
  }

  /// تغيير وضع الاتصال وحفظه؛ يبقى الاختيار بعد إغلاق التطبيق.
  /// Change and persist the connection mode; the choice survives app restarts.
  Future<void> setUseLocalUrl(bool value) async {
    _useLocalUrl = value;
    await storage.saveApiUseLocal(value);
    updateBaseUrl(value ? _localUrl : _internetUrl);
  }

  /// تهيئة الرابط الأساسي من الذاكرة المشفرة إذا كان موجوداً
  Future<void> initializeBaseUrl() async {
    final savedLocal = await storage.getApiLocalUrl();
    final savedInternet = await storage.getApiInternetUrl();
    final legacyUrl = await storage.getApiBaseUrl();
    _localUrl = savedLocal?.trim().isNotEmpty == true
        ? savedLocal!.trim()
        : ApiConstants.defaultLocalApiUrl;
    _internetUrl = savedInternet?.trim().isNotEmpty == true
        ? savedInternet!.trim()
        : (legacyUrl?.trim().isNotEmpty == true
              ? legacyUrl!.trim()
              : ApiConstants.defaultInternetApiUrl);
    _useLocalUrl = await storage.getApiUseLocal();
    updateBaseUrl(_useLocalUrl ? _localUrl : _internetUrl);
  }
}
