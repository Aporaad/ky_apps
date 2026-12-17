import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/network/write_retry_queue.dart';

void main() {
  group('WriteRetryQueue', () {
    test('enqueues POST/PUT, skips GET and auth/login, deduplicates', () {
      final dio = Dio();
      final queue = WriteRetryQueue(dioProvider: () => dio);

      queue.enqueueIfEligible(RequestOptions(path: '/customers', method: 'GET'));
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
        RequestOptions(path: '/customers/1', method: 'PUT', data: {'name': 'خالد'}),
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
