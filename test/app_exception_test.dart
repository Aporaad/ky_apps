import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/network/app_exception.dart';
import 'package:ky_apps/core/network/error_interceptor.dart';
import 'package:ky_apps/core/storage/secure_storage_service.dart';

/// يبني DioException جاهزًا للتصنيف — نفس نموذج session_logout_guard_test.dart
/// Builds a ready-to-classify DioException — the same harness as session_logout_guard_test.dart.
DioException _makeError({
  required String path,
  required DioExceptionType type,
  int? statusCode,
  Map<String, dynamic> extra = const {},
  Object? responseData,
  String? message,
}) {
  final options = RequestOptions(path: path, extra: extra);
  return DioException(
    requestOptions: options,
    type: type,
    message: message,
    response: statusCode == null
        ? null
        : Response(
            requestOptions: options,
            statusCode: statusCode,
            data: responseData,
          ),
  );
}

/// يلتقط قرار المعترض دون إكمال completer الـ dio — تجاوز مباشر بدل استدعاء super
/// Captures the interceptor's decision without completing dio's completer — a direct
/// override instead of calling super.
class _RecordingHandler extends ErrorInterceptorHandler {
  DioException? forwarded;
  Response? resolved;

  @override
  void next(DioException error) {
    forwarded = error;
  }

  @override
  void resolve(Response response) {
    resolved = response;
  }
}

class _SpyStorage extends SecureStorageService {
  int clearAllCalls = 0;

  @override
  Future<void> clearAll() async {
    clearAllCalls++;
  }
}

void main() {
  group('AppException — the three-failure classification', () {
    test('transient network failures are retryable and never touch the session',
        () {
      const networkTypes = [
        DioExceptionType.connectionTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.receiveTimeout,
        DioExceptionType.connectionError,
        DioExceptionType.unknown,
        DioExceptionType.transformTimeout,
      ];
      for (final type in networkTypes) {
        final failure = AppException.from(
          _makeError(path: '/api/customers', type: type),
        );
        expect(failure.category, AppFailureCategory.transientNetwork,
            reason: type.name);
        expect(failure.isRetryable, isTrue, reason: type.name);
        expect(failure.requiresReauthentication, isFalse, reason: type.name);
        expect(failure.statusCode, isNull, reason: type.name);
        final isTimeout = type == DioExceptionType.connectionTimeout ||
            type == DioExceptionType.sendTimeout ||
            type == DioExceptionType.receiveTimeout;
        expect(
          failure.message,
          isTimeout ? AppException.timeoutMessage : AppException.networkMessage,
          reason: type.name,
        );
      }
    });

    test('a plain 401 is the one real session end', () {
      final failure = AppException.from(
        _makeError(
          path: '/api/customers',
          type: DioExceptionType.badResponse,
          statusCode: 401,
        ),
      );
      expect(failure.category, AppFailureCategory.sessionExpired);
      expect(failure.requiresReauthentication, isTrue);
      expect(failure.isRetryable, isFalse);
      expect(failure.statusCode, 401);
      expect(failure.message, AppException.sessionExpiredMessage);
    });

    test('a 401 from sign-in endpoints and fallback retries is not session news',
        () {
      const authPaths = ['/auth/login', '/auth/biometric/login'];
      for (final path in authPaths) {
        final failure = AppException.from(
          _makeError(
            path: path,
            type: DioExceptionType.badResponse,
            statusCode: 401,
          ),
        );
        expect(failure.category, AppFailureCategory.serverRejection,
            reason: path);
        expect(failure.requiresReauthentication, isFalse, reason: path);
        expect(failure.isRetryable, isFalse, reason: path);
      }

      final fallback = AppException.from(
        _makeError(
          path: '/api/customers',
          type: DioExceptionType.badResponse,
          statusCode: 401,
          extra: const {'api_fallback_retry': true},
        ),
      );
      expect(fallback.category, AppFailureCategory.serverRejection);
      expect(fallback.requiresReauthentication, isFalse);
    });

    test('server denials carry the envelope message and never touch the session',
        () {
      const codes = [400, 403, 404, 422, 500];
      for (final code in codes) {
        final failure = AppException.from(
          _makeError(
            path: '/api/customers',
            type: DioExceptionType.badResponse,
            statusCode: code,
            responseData: const {'message': 'الرصيد غير كافٍ'},
          ),
        );
        expect(failure.category, AppFailureCategory.serverRejection,
            reason: '$code');
        expect(failure.requiresReauthentication, isFalse, reason: '$code');
        expect(failure.isRetryable, isFalse, reason: '$code');
        expect(failure.message, 'الرصيد غير كافٍ', reason: '$code');
        expect(failure.statusCode, code);
      }
    });

    test('an empty or missing envelope message falls back to the fixed text', () {
      final blank = AppException.from(
        _makeError(
          path: '/api/customers',
          type: DioExceptionType.badResponse,
          statusCode: 500,
          responseData: const {'message': '   '},
        ),
      );
      expect(blank.message, AppException.serverErrorMessage);

      final noBody = AppException.from(
        _makeError(
          path: '/api/customers',
          type: DioExceptionType.badResponse,
          statusCode: 403,
        ),
      );
      expect(noBody.message, AppException.serverErrorMessage);
    });

    test('a bad certificate is a real error, not a retry and not a session end',
        () {
      final failure = AppException.from(
        _makeError(path: '/api/customers', type: DioExceptionType.badCertificate),
      );
      expect(failure.category, AppFailureCategory.serverRejection);
      expect(failure.isRetryable, isFalse);
      expect(failure.requiresReauthentication, isFalse);
    });

    test('cancellation is its own category — news about neither network nor session',
        () {
      final failure = AppException.from(
        _makeError(path: '/api/customers', type: DioExceptionType.cancel),
      );
      expect(failure.category, AppFailureCategory.cancelled);
      expect(failure.isCancellation, isTrue);
      expect(failure.isRetryable, isFalse);
      expect(failure.requiresReauthentication, isFalse);
      expect(failure.message, AppException.cancelledMessage);
    });

    test('the static transient-network policy mirrors the category decision', () {
      expect(
        AppException.isTransientNetwork(_makeError(
          path: '/x',
          type: DioExceptionType.connectionError,
        )),
        isTrue,
      );
      expect(
        AppException.isTransientNetwork(_makeError(
          path: '/x',
          type: DioExceptionType.badResponse,
          statusCode: 401,
        )),
        isFalse,
      );
      expect(
        AppException.isTransientNetwork(_makeError(
          path: '/x',
          type: DioExceptionType.badResponse,
          statusCode: 403,
        )),
        isFalse,
      );
    });

    test('the original DioException travels with the classification for logs',
        () {
      final error = _makeError(
        path: '/api/customers',
        type: DioExceptionType.badResponse,
        statusCode: 401,
      );
      final failure = AppException.from(error);
      expect(failure.original, same(error));
    });
  });

  group('ErrorInterceptor — decisions via the unified classification', () {
    test('a cancelled request resolves to the synthetic body and never touches auth',
        () async {
      final storage = _SpyStorage();
      var unauthorizedCalls = 0;
      final interceptor = ErrorInterceptor(
        storage,
        onUnauthorized: () => unauthorizedCalls++,
      );
      final handler = _RecordingHandler();

      await interceptor.onError(
        _makeError(path: '/api/customers', type: DioExceptionType.cancel),
        handler,
      );

      expect(handler.resolved, isNotNull);
      expect(handler.forwarded, isNull);
      expect(handler.resolved!.statusCode, 200);
      expect(handler.resolved!.data, <String, dynamic>{
        'success': false,
        'cancelled': true,
        'data': <dynamic>[],
        'meta': <String, dynamic>{},
      });
      expect(unauthorizedCalls, 0);
      expect(storage.clearAllCalls, 0);
    });

    test('a plain 401 notifies the auth callback once and rewrites the message',
        () async {
      final storage = _SpyStorage();
      var unauthorizedCalls = 0;
      final interceptor = ErrorInterceptor(
        storage,
        onUnauthorized: () => unauthorizedCalls++,
      );
      final handler = _RecordingHandler();
      final err = _makeError(
        path: '/api/customers',
        type: DioExceptionType.badResponse,
        statusCode: 401,
        message: 'Unauthenticated',
      );

      await interceptor.onError(err, handler);

      expect(handler.forwarded, isNotNull);
      expect(handler.forwarded!.message, AppException.sessionExpiredMessage);
      expect(handler.forwarded!.response?.statusCode, 401);
      expect(handler.forwarded, isNot(same(err)));
      expect(unauthorizedCalls, 1);
      expect(storage.clearAllCalls, 0);
    });

    test('a 401 without a callback falls back to clearing storage (legacy path)',
        () async {
      final storage = _SpyStorage();
      final interceptor = ErrorInterceptor(storage);
      final handler = _RecordingHandler();

      await interceptor.onError(
        _makeError(
          path: '/api/customers',
          type: DioExceptionType.badResponse,
          statusCode: 401,
        ),
        handler,
      );

      expect(storage.clearAllCalls, 1);
      expect(handler.forwarded!.message, AppException.sessionExpiredMessage);
    });

    test('a 401 from sign-in endpoints passes through untouched', () async {
      final storage = _SpyStorage();
      var unauthorizedCalls = 0;
      final interceptor = ErrorInterceptor(
        storage,
        onUnauthorized: () => unauthorizedCalls++,
      );
      const authPaths = ['/auth/login', '/auth/biometric/login'];

      for (final path in authPaths) {
        final handler = _RecordingHandler();
        final err = _makeError(
          path: path,
          type: DioExceptionType.badResponse,
          statusCode: 401,
          message: 'Unauthenticated',
        );

        await interceptor.onError(err, handler);

        expect(handler.forwarded!.message, AppException.serverErrorMessage, reason: path);
        expect(unauthorizedCalls, 0, reason: path);
        expect(storage.clearAllCalls, 0, reason: path);
      }
    });

    test('a fallback-retry 401 passes through untouched', () async {
      final storage = _SpyStorage();
      var unauthorizedCalls = 0;
      final interceptor = ErrorInterceptor(
        storage,
        onUnauthorized: () => unauthorizedCalls++,
      );
      final handler = _RecordingHandler();
      final err = _makeError(
        path: '/api/customers',
        type: DioExceptionType.badResponse,
        statusCode: 401,
        extra: const {'api_fallback_retry': true},
      );

      await interceptor.onError(err, handler);

      expect(handler.forwarded!.message, AppException.serverErrorMessage);
      expect(unauthorizedCalls, 0);
      expect(storage.clearAllCalls, 0);
    });

    test('a network failure passes through untouched — no session, no storage, no rewrite',
        () async {
      final storage = _SpyStorage();
      var unauthorizedCalls = 0;
      final interceptor = ErrorInterceptor(
        storage,
        onUnauthorized: () => unauthorizedCalls++,
      );
      final handler = _RecordingHandler();
      final err = _makeError(
        path: '/api/customers',
        type: DioExceptionType.connectionError,
        message: 'Connection refused',
      );

      await interceptor.onError(err, handler);

      expect(handler.forwarded!.message, AppException.networkMessage);
      expect(unauthorizedCalls, 0);
      expect(storage.clearAllCalls, 0);
    });

    test('a server denial passes through untouched', () async {
      final storage = _SpyStorage();
      var unauthorizedCalls = 0;
      final interceptor = ErrorInterceptor(
        storage,
        onUnauthorized: () => unauthorizedCalls++,
      );
      final handler = _RecordingHandler();
      final err = _makeError(
        path: '/api/customers',
        type: DioExceptionType.badResponse,
        statusCode: 403,
        message: 'Forbidden',
      );

      await interceptor.onError(err, handler);

      expect(handler.forwarded!.message, AppException.serverErrorMessage);
      expect(unauthorizedCalls, 0);
      expect(storage.clearAllCalls, 0);
    });
  });
}
