import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/network/dio_client.dart';
import 'package:ky_apps/core/storage/secure_storage_service.dart';
import 'package:ky_apps/core/utils/biometric_service.dart';
import 'package:ky_apps/features/auth/data/models/biometric_enrollment_result.dart';
import 'package:ky_apps/features/auth/data/repositories/auth_repository.dart';
import 'package:ky_apps/features/auth/presentation/providers/auth_notifier.dart';
import 'package:ky_apps/features/settings/presentation/providers/biometric_settings_notifier.dart';

/// ردّ آلي لطبقة Dio — بلا شبكة ولا تخزين آمن
/// A scripted Dio adapter — no network, no secure storage.
class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.reply);

  final Future<ResponseBody> Function(RequestOptions options) reply;
  int calls = 0;
  RequestOptions? lastOptions;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    calls++;
    lastOptions = options;
    return reply(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object body, int status) {
  return ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

/// مستودع على محوّل آلي؛ المعترضات تُمسح كي لا يلمس `AuthInterceptor` التخزين
/// A repository on a stub adapter; interceptors are cleared so nothing reads secure storage.
AuthRepository _repo(_StubAdapter adapter, [SecureStorageService? storage]) {
  final secure = storage ?? SecureStorageService();
  final client = DioClient(storage: secure);
  client.dio.interceptors.clear();
  client.dio.httpClientAdapter = adapter;
  return AuthRepository(client: client, storage: secure);
}

Future<BiometricEnrollmentResult> _enroll(_StubAdapter adapter) {
  return _repo(adapter).registerBiometric(
    deviceToken: 'token-123',
    deviceName: 'samsung SM-T878U',
    platform: 'android',
  );
}

/// خدمة بصمة مزيّفة: الجهاز يدعم البصمة والمستخدم يؤكدها
/// A fake biometric service: the device supports it and the user confirms.
class _FakeBiometricService extends BiometricService {
  @override
  Future<BiometricCapability> checkSupport() async =>
      BiometricCapability.fingerprint;

  @override
  Future<bool> authenticate({required String reason}) async => true;
}

/// تخزين آمن مزيّف للمفاتيح التي تمسّها الشاشة فقط
/// Fake secure storage for the keys this screen actually touches.
class _FakeStorage extends SecureStorageService {
  bool enabled = false;
  bool cleared = false;
  String? deviceId;

  @override
  Future<bool> getBiometricEnabled() async => enabled;

  @override
  Future<String?> getBiometricDeviceId() async => deviceId;

  @override
  Future<void> saveBiometricDeviceId(String value) async {
    deviceId = value;
  }

  @override
  Future<void> saveBiometricEnabled(bool value) async {
    enabled = value;
  }

  @override
  Future<void> clearBiometricData() async {
    cleared = true;
    enabled = false;
  }

  @override
  Future<void> saveUserId(int userId) async {}
}

/// مستودع يعيد نتيجة جاهزة — لاختبار ما تعرضه الشاشة لا ما يفعله الشبكة
/// A repository returning a prepared result, to test what the screen shows.
class _FixedAuthRepository extends AuthRepository {
  _FixedAuthRepository(this.result, SecureStorageService storage)
      : super(client: DioClient(storage: storage), storage: storage);

  final BiometricEnrollmentResult result;

  @override
  Future<BiometricEnrollmentResult> registerBiometric({
    required String deviceToken,
    required String deviceName,
    required String platform,
  }) async {
    return result;
  }
}

void main() {
  group('AuthRepository.registerBiometric — classification', () {
    test('a 200 success envelope reports success', () async {
      final adapter = _StubAdapter(
        (_) async => _json(
          {'success': true, 'message': 'تم تسجيل البصمة بنجاح'},
          200,
        ),
      );

      final result = await _enroll(adapter);

      expect(result.success, isTrue);
      expect(result.failure, BiometricEnrollmentFailure.none);
    });

    test('409 keeps the server message and names the real cause', () async {
      final adapter = _StubAdapter(
        (_) async => _json(
          {
            'success': false,
            'message': 'هذا الجهاز مسجّل لمستخدم آخر، يرجى التواصل مع الإدارة.',
          },
          409,
        ),
      );

      final result = await _enroll(adapter);

      expect(result.success, isFalse);
      expect(result.failure, BiometricEnrollmentFailure.deviceBoundToAnotherUser);
      expect(result.message, contains('مستخدم آخر'));
    });

    test('422 surfaces the first validation message', () async {
      final adapter = _StubAdapter(
        (_) async => _json(
          {
            'success': false,
            'message': 'بيانات غير مكتملة.',
            'errors': {
              'platform': ['المنصة مطلوبة (android أو ios).'],
            },
          },
          422,
        ),
      );

      final result = await _enroll(adapter);

      expect(result.failure, BiometricEnrollmentFailure.invalidRequest);
      expect(result.message, 'المنصة مطلوبة (android أو ios).');
    });

    test('a connection timeout retries once and reports the network, not the server',
        () async {
      final adapter = _StubAdapter(
        (options) async => throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionTimeout,
        ),
      );

      final result = await _enroll(adapter);

      expect(adapter.calls, 2, reason: 'العطل الشبكي العابر يُعاد مرة واحدة');
      expect(result.failure, BiometricEnrollmentFailure.network);
      expect(result.message, contains('تعذّر الوصول إلى السيرفر'));
      expect(result.message, isNot(contains('فشل تسجيل البصمة')));
    });

    test('a 500 is not retried and reports a server error with its status', () async {
      final adapter = _StubAdapter(
        (_) async => _json({'success': false, 'message': 'Server Error'}, 500),
      );

      final result = await _enroll(adapter);

      expect(adapter.calls, 1);
      expect(result.failure, BiometricEnrollmentFailure.server);
      expect(result.message, contains('500'));
    });

    test('revoke retries a dropped connection and still clears the device locally',
        () async {
      final adapter = _StubAdapter(
        (options) async => throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionTimeout,
        ),
      );
      final storage = _FakeStorage();

      final revoked = await _repo(adapter, storage).revokeBiometric();

      expect(adapter.calls, 2, reason: 'الإلغاء عائد الكتابة فيُعاد مرة واحدة');
      expect(revoked, isFalse);
      expect(storage.enabled, isFalse, reason: 'بقاء البصمة محلياً أسوأ من فشل الطلب');
    });

    test('a 401 on biometric login clears the stale local enrollment', () async {
      // بعد تحديث غيّر معرّف التثبيت، يصبح التوكن القديم مرفوضاً: يجب أن تُمحى الحالة
      // المحلية كي لا يبقى زر بصمة يعِد بدخول مستحيل.
      // After an update changes the install id, the old token is refused: the local state must
      // be wiped so no fingerprint button keeps promising an impossible login.
      final adapter = _StubAdapter(
        (_) async => _json(
          {
            'success': false,
            'message': 'فشل التحقق، يرجى إعادة تفعيل البصمة من الإعدادات.',
          },
          401,
        ),
      );
      final storage = _FakeStorage()..enabled = true;

      final response = await _repo(adapter, storage).biometricLogin(
        userId: 7,
        deviceToken: 'legacy-token',
        userType: 'employee',
      );

      expect(response.success, isFalse);
      expect(storage.cleared, isTrue);
      expect(storage.enabled, isFalse);
    });
  });

  group('BiometricSettingsNotifier.toggleBiometric', () {
    test('shows the classified message instead of the old generic failure',
        () async {
      final storage = _FakeStorage();
      const result = BiometricEnrollmentResult.failed(
        BiometricEnrollmentFailure.deviceBoundToAnotherUser,
        'هذا الجهاز مسجّل لمستخدم آخر. اطلب من الإدارة إلغاء ربطه.',
      );

      final container = ProviderContainer(
        overrides: [
          secureStorageProvider.overrideWithValue(storage),
          authRepositoryProvider
              .overrideWithValue(_FixedAuthRepository(result, storage)),
          biometricServiceProvider.overrideWithValue(_FakeBiometricService()),
        ],
      );
      addTearDown(container.dispose);

      // ننتظر تحميل الحالة الأولي كي لا يبدّل `isLoading` أثناء التفعيل
      // Await the initial load so its isLoading flag cannot interleave with the toggle.
      await container.read(biometricSettingsNotifierProvider.notifier).loadSettings();

      final enabled =
          await container.read(biometricSettingsNotifierProvider.notifier).toggleBiometric(true);
      final state = container.read(biometricSettingsNotifierProvider);

      expect(enabled, isFalse);
      expect(state.isLoading, isFalse);
      expect(state.isEnabled, isFalse);
      expect(state.errorMessage, result.message);
      expect(storage.enabled, isFalse);
    });
  });
}
