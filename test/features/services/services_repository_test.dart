import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/network/dio_client.dart';
import 'package:ky_apps/core/storage/secure_storage_service.dart';
import 'package:ky_apps/features/services/data/models/message_filter.dart';
import 'package:ky_apps/features/services/data/models/message_model.dart';
import 'package:ky_apps/features/services/data/models/subscription_probe_result.dart';
import 'package:ky_apps/features/services/data/repositories/message_repository.dart';
import 'package:ky_apps/features/services/data/repositories/provider_repository.dart';

/// اختبارات المستودع — Dio حقيقي بمحوّل adapter وهمي، بلا منصة ولا شبكة
/// Repository tests — a real Dio with a fake adapter, no platform and no network.
///
/// نمسح المعترضات (كي لا يلمس `AuthInterceptor` التخزين الآمن) ونحقن adapter يعيد JSON جاهزًا
/// أو يرمي ما يحاكي الإلغاء/العطل — فنختبر منطق المستودع نفسه لا الشبكة.
/// Interceptors are cleared (so AuthInterceptor never touches secure storage) and a fake adapter
/// returns canned JSON or throws to simulate cancellation/failure — testing the repo's own logic.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.onFetch);

  final ResponseBody Function(RequestOptions options) onFetch;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async =>
      onFetch(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Map<String, dynamic> body) => ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

DioClient _client(_FakeAdapter adapter) {
  final client = DioClient(storage: SecureStorageService());
  client.dio.interceptors.clear();
  client.dio.httpClientAdapter = adapter;
  return client;
}

void main() {
  group('ProviderRepository', () {
    test('parses the list on success', () async {
      final repo = ProviderRepository(
        client: _client(_FakeAdapter((o) => _json({
              'success': true,
              'data': [
                {'PROVIDER_ID': 1, 'PROVIDER_NAME': 'A', 'STATUS': 1},
                {'PROVIDER_ID': 2, 'PROVIDER_NAME': 'B', 'STATUS': 0},
              ],
            }))),
      );
      final list = await repo.fetchProviders();
      expect(list, hasLength(2));
      expect(list.first.providerId, 1);
      expect(list.last.isEnabled, isFalse);
    });

    test('returns an empty list when success is false', () async {
      final repo = ProviderRepository(
        client: _client(_FakeAdapter((o) => _json({'success': false, 'data': []}))),
      );
      expect(await repo.fetchProviders(), isEmpty);
    });

    test('swallows a cancelled request and returns an empty list', () async {
      final repo = ProviderRepository(
        client: _client(_FakeAdapter(
          (o) => throw DioException(
            requestOptions: o,
            type: DioExceptionType.cancel,
          ),
        )),
      );
      expect(await repo.fetchProviders(), isEmpty);
    });

    test('createProvider surfaces the server message', () async {
      final repo = ProviderRepository(
        client: _client(_FakeAdapter((o) => _json({
              'success': true,
              'message': 'تمت الإضافة',
              'provider_id': 42,
            }))),
      );
      final res = await repo.createProvider({'provider_name': 'X'});
      expect(res.success, isTrue);
      expect(res.message, 'تمت الإضافة');
      expect(res.data, 42);
    });

    test('a transport error becomes a failed ServiceResult', () async {
      final repo = ProviderRepository(
        client: _client(_FakeAdapter(
          (o) => throw DioException(
            requestOptions: o,
            type: DioExceptionType.connectionTimeout,
            message: 'timeout',
          ),
        )),
      );
      final res = await repo.createProvider({});
      expect(res.success, isFalse);
      expect(res.message, isNotEmpty);
    });

    test('a subscription probe parses the verdict payload', () async {
      final repo = ProviderRepository(
        client: _client(_FakeAdapter((o) => _json({
              'success': true,
              'data': {
                'service_type': 'WHATSAPP',
                'reachable': true,
                'http_status': 401,
                'latency_ms': 38,
                'verdict': 'unauthorized',
                'detail_ar': 'المفتاح منتهٍ',
                'checked_at': '2026-11-23 10:00:00',
              },
            }))),
      );

      final res = await repo.testSubscription(3);

      expect(res.success, isTrue);
      expect(res.data, isA<SubscriptionProbeResult>());

      final probe = res.data as SubscriptionProbeResult;
      expect(probe.verdict, 'unauthorized');
      expect(probe.isReady, isFalse);
      expect(probe.verdictLabelAr, 'المفتاح غير صالح');
    });
  });

  group('MessageRepository', () {
    test('enqueues and returns the whole response body', () async {
      final repo = MessageRepository(
        client: _client(_FakeAdapter((o) => _json({
              'success': true,
              'message': 'queued',
              'ids': [7, 8],
              'queued': 2,
            }))),
        basePath: '/sms',
      );
      final res = await repo.enqueue({'msg_text': 'hi', 'mobile_no': '0500'});

      expect(res.success, isTrue);
      expect(res.data['ids'], [7, 8]);
      expect(res.data['queued'], 2);
    });

    test('the list request carries the filter and parses counts', () async {
      RequestOptions? captured;

      final repo = MessageRepository(
        client: _client(_FakeAdapter((o) {
          captured = o;
          return _json({
            'success': true,
            'data': [
              {
                'id': 3,
                'source': 'archive',
                'status': 'sent',
                'message_text': 'مرحبًا',
                'is_sent': 'Y',
                'actions': ['view', 'delete'],
              },
            ],
            'meta': {
              'total': 1,
              'page': 1,
              'limit': 50,
              'pages': 1,
              'counts': {'all': 1, 'sent': 1, 'pending': 0},
            },
          });
        })),
        basePath: '/whatsapp',
      );

      final page = await repo.fetchPage(
        const MessageFilter(status: 'sent', search: 'خالد', sort: 'id', dir: 'asc'),
        page: 2,
      );

      expect(captured!.queryParameters['status'], 'sent');
      expect(captured!.queryParameters['search'], 'خالد');
      expect(captured!.queryParameters['sort'], 'id');
      expect(captured!.queryParameters['dir'], 'asc');
      expect(captured!.queryParameters['page'], 2);

      expect(page.rows, hasLength(1));
      expect(page.rows.first.id, 3);
      expect(page.rows.first.can(MessageAction.view), isTrue);
      expect(page.counts['sent'], 1);
      expect(page.total, 1);
    });

    test('a bulk action posts the ids and reports per-id results', () async {
      RequestOptions? captured;

      final repo = MessageRepository(
        client: _client(_FakeAdapter((o) {
          captured = o;
          return _json({
            'success': true,
            'message': 'نجح 2 من 2',
            'requested': 2,
            'done': 2,
            'results': [
              {'id': 1, 'status': 'ok'},
              {'id': 2, 'status': 'ok'},
            ],
          });
        })),
        basePath: '/whatsapp',
      );

      final res = await repo.bulk('resend', [1, 2]);

      expect(captured!.path, '/whatsapp/messages/bulk/resend');
      expect(captured!.data, {'ids': [1, 2]});
      expect(res.success, isTrue);
      expect(res.data['done'], 2);
    });
  });
}
