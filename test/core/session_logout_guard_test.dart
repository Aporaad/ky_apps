import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/constants/api_constants.dart';
import 'package:ky_apps/core/network/error_interceptor.dart';
import 'package:ky_apps/core/storage/secure_storage_service.dart';

class _FakeStorage extends SecureStorageService {
  int clearAllCalls = 0;

  @override
  Future<void> clearAll() async {
    clearAllCalls++;
  }
}

class _CapturingErrorHandler extends ErrorInterceptorHandler {
  DioException? forwardedError;

  @override
  void next(DioException err) {
    forwardedError = err;
  }
}

DioException _make401({
  required String path,
  Map<String, dynamic>? extra,
}) {
  final options = RequestOptions(path: path, extra: extra);
  return DioException(
    requestOptions: options,
    response: Response(
      requestOptions: options,
      statusCode: 401,
    ),
    type: DioExceptionType.badResponse,
  );
}

void main() {
  group('ErrorInterceptor — 401 session logout guard', () {
    test('ignores 401 from api_fallback_retry so cross-env retry does not nuke session', () async {
      final storage = _FakeStorage();
      var unauthorizedCount = 0;
      final interceptor = ErrorInterceptor(
        storage,
        onUnauthorized: () => unauthorizedCount++,
      );
      final handler = _CapturingErrorHandler();
      final err = _make401(
        path: ApiConstants.tailoringCreateQuote,
        extra: const {'api_fallback_retry': true},
      );

      await interceptor.onError(err, handler);

      expect(storage.clearAllCalls, 0);
      expect(unauthorizedCount, 0);
      expect(handler.forwardedError, same(err));
    });

    test('ignores 401 from login and biometric login endpoints', () async {
      final storage = _FakeStorage();
      var unauthorizedCount = 0;
      final interceptor = ErrorInterceptor(
        storage,
        onUnauthorized: () => unauthorizedCount++,
      );

      await interceptor.onError(
        _make401(path: ApiConstants.login),
        _CapturingErrorHandler(),
      );
      await interceptor.onError(
        _make401(path: ApiConstants.biometricLogin),
        _CapturingErrorHandler(),
      );

      expect(storage.clearAllCalls, 0);
      expect(unauthorizedCount, 0);
    });

    test('triggers clearAll and onUnauthorized on normal 401', () async {
      final storage = _FakeStorage();
      var unauthorizedCount = 0;
      final interceptor = ErrorInterceptor(
        storage,
        onUnauthorized: () => unauthorizedCount++,
      );
      final handler = _CapturingErrorHandler();
      final err = _make401(path: ApiConstants.tailoringCreateQuote);

      await interceptor.onError(err, handler);

      expect(storage.clearAllCalls, 1);
      expect(unauthorizedCount, 1);
      expect(handler.forwardedError, same(err));
    });
  });
}
