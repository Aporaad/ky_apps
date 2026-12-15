import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/constants/api_constants.dart';
import 'package:ky_apps/core/network/auth_interceptor.dart';
import 'package:ky_apps/core/network/dio_client.dart';
import 'package:ky_apps/core/storage/secure_storage_service.dart';
import 'package:ky_apps/features/tailoring/data/models/tailoring_create_models.dart';
import 'package:ky_apps/features/tailoring/data/repositories/tailoring_create_repository.dart';

/// تخزين آمن وهمي في الذاكرة لاختبار AuthInterceptor بدون قنوات المنصة.
/// In-memory fake secure storage for testing AuthInterceptor without platform channels.
class _FakeStorage extends SecureStorageService {
  final Map<String, String> _map = {};

  @override
  Future<String?> getToken() async => _map['token'];

  @override
  Future<void> saveToken(String token) async => _map['token'] = token;

  @override
  Future<String?> getBiometricDeviceId() async => _map['install_id'];

  @override
  Future<void> saveBiometricDeviceId(String id) async => _map['install_id'] = id;
}

void main() {
  group('generateTailoringClientRequestId', () {
    test('generates valid RFC 4122 UUID v4 strings and unique values', () {
      final id1 = generateTailoringClientRequestId();
      final id2 = generateTailoringClientRequestId();
      final uuidV4 = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      );

      expect(uuidV4.hasMatch(id1), isTrue);
      expect(uuidV4.hasMatch(id2), isTrue);
      expect(id1, isNot(equals(id2)));
    });
  });

  group('AuthInterceptor X-Device-Id header', () {
    test('attaches X-Device-Id on authenticated requests', () async {
      final storage = _FakeStorage();
      await storage.saveToken('tok-123');

      final dio = Dio(BaseOptions(baseUrl: 'http://example.test'));
      dio.interceptors.add(
        AuthInterceptor(
          storage,
          deviceTokenResolver: () async => 'device-hash-abc',
        ),
      );

      String? capturedDeviceId;
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            capturedDeviceId = options.headers['X-Device-Id'] as String?;
            handler.resolve(
              Response(requestOptions: options, statusCode: 200, data: const {}),
            );
          },
        ),
      );

      await dio.get('/ping');
      expect(capturedDeviceId, 'device-hash-abc');
    });

    test('does not attach X-Device-Id on unauthenticated requests', () async {
      final storage = _FakeStorage();
      final dio = Dio(BaseOptions(baseUrl: 'http://example.test'));
      dio.interceptors.add(
        AuthInterceptor(
          storage,
          deviceTokenResolver: () async => 'device-hash-abc',
        ),
      );

      String? capturedDeviceId = 'sentinel';
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            capturedDeviceId = options.headers['X-Device-Id'] as String?;
            handler.resolve(
              Response(requestOptions: options, statusCode: 200, data: const {}),
            );
          },
        ),
      );

      await dio.get('/hello');
      expect(capturedDeviceId, isNull);
    });
  });

  group('TailoringCreateRepository dedup & error classification', () {
    test(
      'saveBill sends X-Client-Request-Id and handles duplicate:true as success',
      () async {
        final storage = _FakeStorage();
        await storage.saveToken('tok-1');
        final client = DioClient(storage: storage);
        final repo = TailoringCreateRepository(client: client);

        String? capturedHeader;
        Duration? capturedReceiveTimeout;
        client.dio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              if (options.path == ApiConstants.tailoringCreateBills) {
                capturedHeader = options.headers['X-Client-Request-Id'] as String?;
                capturedReceiveTimeout = options.receiveTimeout;
                handler.resolve(
                  Response(
                    requestOptions: options,
                    statusCode: 200,
                    data: {
                      'success': true,
                      'duplicate': true,
                      'data': {
                        'bill_no': 101,
                        'year': 2026,
                        'manual_bill_no': 55,
                        'ohid': 777,
                        'entry_no': 888,
                        'total': 5000,
                        'paid': 1000,
                        'remaining': 4000,
                        'pieces_count': 1,
                        'customer_created': false,
                      },
                    },
                  ),
                );
                return;
              }
              handler.resolve(
                Response(requestOptions: options, statusCode: 200, data: const {}),
              );
            },
          ),
        );

        final result = await repo.saveBill(
          const {'header': {}},
          clientRequestId: 'req-uuid-1',
        );

        expect(capturedHeader, 'req-uuid-1');
        expect(capturedReceiveTimeout, const Duration(seconds: 60));
        expect(result.duplicate, isTrue);
        expect(result.billNo, 101);
        expect(result.manualBillNo, 55);
      },
    );

    test('saveBill classifies timeout as ambiguous network error', () async {
      final storage = _FakeStorage();
      await storage.saveToken('tok-1');
      final client = DioClient(storage: storage);
      final repo = TailoringCreateRepository(client: client);

      client.dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.path == ApiConstants.tailoringCreateBills) {
              handler.reject(
                DioException(
                  requestOptions: options,
                  type: DioExceptionType.receiveTimeout,
                ),
              );
              return;
            }
            handler.resolve(
              Response(requestOptions: options, statusCode: 200, data: const {}),
            );
          },
        ),
      );

      await expectLater(
        () => repo.saveBill(const {}, clientRequestId: 'req-uuid-2'),
        throwsA(
          isA<TailoringCreateException>()
              .having((e) => e.isAmbiguousNetworkError, 'ambiguous', isTrue)
              .having(
                (e) => e.message,
                'message',
                contains('قد تكون الفاتورة محفوظة'),
              ),
        ),
      );
    });

    test('saveBill classifies 403, 422 and 500 explicitly', () async {
      final storage = _FakeStorage();
      await storage.saveToken('tok-1');

      for (final entry in [
        (403, 'ممنوع', (TailoringCreateException e) => e.isForbidden),
        (422, 'بيانات ناقصة', (TailoringCreateException e) => e.isValidationError),
        (500, 'خطأ خادم', (TailoringCreateException e) => e.isServerError),
      ]) {
        final client = DioClient(storage: storage);
        final repo = TailoringCreateRepository(client: client);
        client.dio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              if (options.path == ApiConstants.tailoringCreateBills) {
                handler.reject(
                  DioException(
                    requestOptions: options,
                    type: DioExceptionType.badResponse,
                    response: Response(
                      requestOptions: options,
                      statusCode: entry.$1,
                      data: {'success': false, 'message': entry.$2},
                    ),
                  ),
                );
                return;
              }
              handler.resolve(
                Response(requestOptions: options, statusCode: 200, data: const {}),
              );
            },
          ),
        );

        await expectLater(
          () => repo.saveBill(const {}, clientRequestId: 'req-uuid-3'),
          throwsA(
            isA<TailoringCreateException>()
                .having((e) => e.isAmbiguousNetworkError, 'ambiguous', isFalse)
                .having(entry.$3, 'classification', isTrue),
          ),
        );
      }
    });

    test('checkBillSaveStatus parses committed and uncommitted answers', () async {
      final storage = _FakeStorage();
      await storage.saveToken('tok-1');
      final client = DioClient(storage: storage);
      final repo = TailoringCreateRepository(client: client);

      client.dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.path.endsWith('/req-yes')) {
              handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: {
                    'success': true,
                    'committed': true,
                    'duplicate': true,
                    'data': {
                      'bill_no': 202,
                      'year': 2026,
                      'manual_bill_no': 66,
                      'total': 3000,
                      'paid': 0,
                      'remaining': 3000,
                      'pieces_count': 1,
                      'customer_created': false,
                    },
                  },
                ),
              );
              return;
            }
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {'success': true, 'committed': false, 'data': null},
              ),
            );
          },
        ),
      );

      final yes = await repo.checkBillSaveStatus('req-yes');
      expect(yes.committed, isTrue);
      expect(yes.result?.billNo, 202);
      expect(yes.result?.duplicate, isTrue);

      final no = await repo.checkBillSaveStatus('req-no');
      expect(no.committed, isFalse);
      expect(no.result, isNull);
    });
  });
}
