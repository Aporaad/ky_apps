import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dm_app/core/network/auth_interceptor.dart';
import 'package:dm_app/core/network/error_interceptor.dart';
import 'package:dm_app/core/network/write_retry_queue.dart';
import 'package:dm_app/core/storage/secure_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemStorage extends SecureStorageService {
  String? token;
  bool cleared = false;

  @override
  Future<String?> getToken() async => token;

  @override
  Future<void> clearAll() async {
    cleared = true;
    token = null;
  }
}

/// محوّل يعيد 401 مع تبديل التوكن قبل الرد لمحاكاة ردّ متأخر من جلسة قديمة.
/// Adapter returning 401 while swapping the token before replying — a late old-session 401.
class _UnauthorizedAdapter implements HttpClientAdapter {
  _UnauthorizedAdapter(this.storage, {this.swapTo});

  final _MemStorage storage;
  final String? swapTo;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (swapTo != null) storage.token = swapTo;
    return ResponseBody.fromString(
      jsonEncode({'message': 'Unauthenticated.'}),
      401,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<Dio> _dioWith401(
  _MemStorage storage,
  _UnauthorizedAdapter adapter,
  void Function() onUnauthorized,
) async {
  final dio = Dio(BaseOptions(baseUrl: 'http://example.test'));
  dio.interceptors.add(
    AuthInterceptor(storage, deviceTokenResolver: () async => 'device-hash'),
  );
  dio.interceptors.add(
    ErrorInterceptor(storage, onUnauthorized: onUnauthorized),
  );
  dio.httpClientAdapter = adapter;
  return dio;
}

void main() {
  group('Stale 401 guard', () {
    test(
      'ignores a late 401 from a request sent with an older token',
      () async {
        final storage = _MemStorage()..token = 'old-token';
        var unauthorizedCalls = 0;
        final dio = await _dioWith401(
          storage,
          _UnauthorizedAdapter(storage, swapTo: 'new-token'),
          () => unauthorizedCalls++,
        );

        await expectLater(
          dio.get('/tailoring/create/reference'),
          throwsA(isA<DioException>()),
        );
        expect(unauthorizedCalls, 0);
        expect(storage.token, 'new-token');
      },
    );

    test(
      'ignores a late 401 from a tokenless request after a new session exists',
      () async {
        final storage = _MemStorage();
        var unauthorizedCalls = 0;
        final dio = await _dioWith401(
          storage,
          _UnauthorizedAdapter(storage, swapTo: 'new-token'),
          () => unauthorizedCalls++,
        );

        await expectLater(
          dio.get('/tailoring/create/reference'),
          throwsA(isA<DioException>()),
        );
        expect(unauthorizedCalls, 0);
      },
    );

    test('reports a 401 whose token still matches the stored token', () async {
      final storage = _MemStorage()..token = 'same-token';
      var unauthorizedCalls = 0;
      final dio = await _dioWith401(
        storage,
        _UnauthorizedAdapter(storage),
        () => unauthorizedCalls++,
      );

      await expectLater(
        dio.get('/tailoring/create/reference'),
        throwsA(isA<DioException>()),
      );
      expect(unauthorizedCalls, 1);
    });
  });

  group('WriteRetryQueue', () {
    test('enqueues POST/PUT, skips GET and auth/login, deduplicates', () {
      final dio = Dio();
      final queue = WriteRetryQueue(dioProvider: () => dio);

      queue.enqueueIfEligible(
        RequestOptions(path: '/customers', method: 'GET'),
      );
      expect(queue.length, 0);

      queue.enqueueIfEligible(
        RequestOptions(path: '/auth/login', method: 'POST', data: {'u': 'a'}),
      );
      expect(queue.length, 0);

      final post = RequestOptions(
        path: '/customers',
        method: 'POST',
        data: {'name': 'أحمد'},
      );
      queue.enqueueIfEligible(post);
      queue.enqueueIfEligible(post);
      expect(queue.length, 1);

      queue.enqueueIfEligible(
        RequestOptions(
          path: '/customers/1',
          method: 'PUT',
          data: {'name': 'خالد'},
        ),
      );
      expect(queue.length, 2);
    });

    test('skips cancelled requests', () {
      final dio = Dio();
      final queue = WriteRetryQueue(dioProvider: () => dio);
      final token = CancelToken()..cancel('cancelled');

      queue.enqueueIfEligible(
        RequestOptions(path: '/customers', method: 'POST', cancelToken: token),
      );
      expect(queue.length, 0);
    });
  });
}
