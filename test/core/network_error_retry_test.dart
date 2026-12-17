import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/storage/secure_storage_service.dart';
import 'package:ky_apps/features/auth/presentation/providers/auth_notifier.dart';
import 'package:ky_apps/routing/app_router.dart';

class _NoTokenStorage extends SecureStorageService {
  @override
  Future<String?> getToken() async => null;
}

class _FailOnceAdapter implements HttpClientAdapter {
  int requestCount = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requestCount++;
    if (requestCount == 1) {
      throw const SocketException('network unavailable');
    }

    return ResponseBody.fromString(
      jsonEncode({'success': true, 'data': {}}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _RequestProbe extends ConsumerWidget {
  const _RequestProbe({required this.method});

  final String method;

  Future<void> _send(WidgetRef ref) async {
    final dio = ref.read(dioClientProvider).dio;
    try {
      if (method == 'GET') {
        await dio.get<dynamic>('/retry-probe');
      } else {
        await dio.post<dynamic>(
          '/tailoring/create/bills',
          data: const {'client_request_id': 'retry-probe'},
        );
      }
    } catch (_) {
      // The network-error dialog is the UI under test.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () => unawaited(_send(ref)),
          child: const Text('send request'),
        ),
      ),
    );
  }
}

Widget _testApp(_FailOnceAdapter adapter, String method) {
  return ProviderScope(
    overrides: [
      secureStorageProvider.overrideWithValue(_NoTokenStorage()),
    ],
    child: MaterialApp(
      navigatorKey: rootNavigatorKey,
      home: Builder(
        builder: (context) {
          // Install the scripted adapter on the production Dio provider instance.
          final scope = ProviderScope.containerOf(context);
          scope.read(dioClientProvider).dio.httpClientAdapter = adapter;
          return _RequestProbe(method: method);
        },
      ),
    ),
  );
}

void main() {
  testWidgets('network retry reuses the current Dio client without self-dependency', (
    tester,
  ) async {
    final adapter = _FailOnceAdapter();
    await tester.pumpWidget(_testApp(adapter, 'GET'));

    await tester.tap(find.text('send request'));
    await tester.pumpAndSettle();
    expect(find.text('إعادة المحاولة'), findsOneWidget);
    expect(adapter.requestCount, 1);

    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pumpAndSettle();

    expect(adapter.requestCount, 2);
    expect(find.text('إعادة المحاولة'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('network dialog does not offer blind retries for write requests', (
    tester,
  ) async {
    final adapter = _FailOnceAdapter();
    await tester.pumpWidget(_testApp(adapter, 'POST'));

    await tester.tap(find.text('send request'));
    await tester.pumpAndSettle();

    expect(adapter.requestCount, 1);
    expect(find.text('إعادة المحاولة'), findsNothing);
    expect(
      find.textContaining('لم يُعَد إرسال العملية تلقائياً'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
