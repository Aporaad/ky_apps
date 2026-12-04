import 'package:dio/dio.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/storage/secure_storage_service.dart';

/// نتيجة فحص الاتصال بالخادم
class ApiConnectionTestResult {
  final bool success;
  final String message;
  final int? statusCode;
  final int? latencyMs;

  const ApiConnectionTestResult({
    required this.success,
    required this.message,
    this.statusCode,
    this.latencyMs,
  });
}

/// مستودع إدارة إعدادات الـ API وفحص الاتصال
class ApiConfigRepository {
  final SecureStorageService _storage;

  ApiConfigRepository({required SecureStorageService storage})
    : _storage = storage;

  /// قراءة عنوان الـ API النشط حالياً (من التخزين المشفر أو القيمة الافتراضية)
  Future<String> getActiveApiUrl() async {
    final savedUrl = await _storage.getApiBaseUrl();
    if (savedUrl != null && savedUrl.trim().isNotEmpty) {
      return savedUrl.trim();
    }
    return ApiConstants.defaultBaseUrl;
  }

  Future<String> getLocalApiUrl() async =>
      (await _storage.getApiLocalUrl())?.trim().isNotEmpty == true
          ? (await _storage.getApiLocalUrl())!.trim()
          : ApiConstants.defaultLocalApiUrl;

  Future<String> getInternetApiUrl() async {
    final saved = await _storage.getApiInternetUrl();
    if (saved?.trim().isNotEmpty == true) return saved!.trim();
    return getActiveApiUrl();
  }

  Future<bool> getUseLocalUrl() => _storage.getApiUseLocal();

  Future<void> saveConnectionUrls({
    required String localUrl,
    required String internetUrl,
  }) async {
    await _storage.saveApiLocalUrl(normalizeUrl(localUrl));
    await _storage.saveApiInternetUrl(normalizeUrl(internetUrl));
  }

  Future<void> saveUseLocalUrl(bool value) => _storage.saveApiUseLocal(value);

  /// حفظ عنوان جديد للـ API
  Future<void> saveApiUrl(String url) async {
    final cleanedUrl = normalizeUrl(url);
    await _storage.saveApiBaseUrl(cleanedUrl);
  }

  /// استعادة العنوان الافتراضي للـ API
  Future<void> resetToDefault() async {
    await _storage.deleteApiBaseUrl();
  }

  /// تنظيف وتنسيق الرابط للتأكد من بنيته الصحيحة
  static String normalizeUrl(String input) {
    var url = input.trim();
    // إزالة السلاش المكرر في النهاية
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    return url;
  }

  /// فحص الاتصال بعنوان الـ API المحدد
  Future<ApiConnectionTestResult> testConnection(String targetUrl) async {
    final normalized = normalizeUrl(targetUrl);

    if (normalized.isEmpty) {
      return const ApiConnectionTestResult(
        success: false,
        message: 'يرجى إدخال عنوان خادم صالح للـ API',
      );
    }

    if (!normalized.startsWith('http://') &&
        !normalized.startsWith('https://')) {
      return const ApiConnectionTestResult(
        success: false,
        message: 'يجب أن يبدأ الرابط بـ http:// أو https://',
      );
    }

    final testDio = Dio(
      BaseOptions(
        connectTimeout: ApiConstants.testTimeout,
        receiveTimeout: ApiConstants.testTimeout,
        headers: {'Accept': 'application/json'},
        followRedirects: false,
        validateStatus: (status) => status == 200,
      ),
    );

    final stopwatch = Stopwatch()..start();

    try {
      // محاولة فحص نقطة النهاية /hello إذا كانت متوفرة
      final testUrl = normalized.endsWith('/api')
          ? '$normalized/hello?_probe=${DateTime.now().microsecondsSinceEpoch}'
          : normalized;

      final response = await testDio.get(testUrl);
      stopwatch.stop();
      final latency = stopwatch.elapsedMilliseconds;

      final data = response.data;
      final isExpectedApiResponse = data is Map &&
          data['message'] == 'Hello from Laravel API';
      if (response.statusCode == 200 && isExpectedApiResponse) {
        return ApiConnectionTestResult(
          success: true,
          message: 'تم الاتصال بخادم API بنجاح.',
          statusCode: response.statusCode,
          latencyMs: latency,
        );
      } else {
        return ApiConnectionTestResult(
          success: false,
          message: response.statusCode == 200
              ? 'تم الوصول إلى العنوان، لكن الاستجابة ليست من خادم API المتوقع.'
              : 'تعذر الوصول إلى نقطة فحص API (رمز الاستجابة: ${response.statusCode}).',
          statusCode: response.statusCode,
          latencyMs: latency,
        );
      }
    } on DioException catch (dioErr) {
      stopwatch.stop();
      String errText;
      switch (dioErr.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          errText =
              'انتهت مهلة محاولة الاتصال بالخادم. تأكد من أن السيرفر يعمل ومن عنوان IP ورقم المنفذ.';
          break;
        case DioExceptionType.connectionError:
          errText =
              'فشل الاتصال بالشبكة أو تعذر الوصول إلى الخادم. تأكد من تشغيل Laravel أو تواجد الجهاز على نفس الشبكة.';
          break;
        default:
          errText = dioErr.message ?? 'حدث خطأ أثناء محاولة فحص الاتصال';
      }
      return ApiConnectionTestResult(
        success: false,
        message: errText,
        latencyMs: stopwatch.elapsedMilliseconds,
      );
    } catch (e) {
      stopwatch.stop();
      return ApiConnectionTestResult(
        success: false,
        message: 'خطأ غير متوقع: $e',
        latencyMs: stopwatch.elapsedMilliseconds,
      );
    } finally {
      testDio.close();
    }
  }
}
