import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../../../../core/utils/biometric_service.dart';
import '../../../../core/utils/device_id_helper.dart';
import '../../../auth/data/repositories/auth_repository.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';

/// مزود خدمة فحص وتوثيق المقاييس الحيوية
final biometricServiceProvider = Provider<BiometricService>((ref) {
  return BiometricService();
});

/// حالة إعدادات المقاييس الحيوية في التطبيق
class BiometricSettingsState {
  final BiometricCapability deviceCapability;
  final bool isEnabled;
  final bool isLoading;
  final String? deviceName;
  final String? platform;
  final String? errorMessage;
  final String? successMessage;

  const BiometricSettingsState({
    this.deviceCapability = BiometricCapability.notSupported,
    this.isEnabled = false,
    this.isLoading = false,
    this.deviceName,
    this.platform,
    this.errorMessage,
    this.successMessage,
  });

  BiometricSettingsState copyWith({
    BiometricCapability? deviceCapability,
    bool? isEnabled,
    bool? isLoading,
    String? deviceName,
    String? platform,
    String? Function()? errorMessage,
    String? Function()? successMessage,
  }) {
    return BiometricSettingsState(
      deviceCapability: deviceCapability ?? this.deviceCapability,
      isEnabled: isEnabled ?? this.isEnabled,
      isLoading: isLoading ?? this.isLoading,
      deviceName: deviceName ?? this.deviceName,
      platform: platform ?? this.platform,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
      successMessage:
          successMessage != null ? successMessage() : this.successMessage,
    );
  }
}

/// إدارة حالة وتفعيل/تعطيل المقاييس الحيوية
class BiometricSettingsNotifier extends Notifier<BiometricSettingsState> {
  @override
  BiometricSettingsState build() {
    Future.microtask(() => loadSettings());
    return const BiometricSettingsState(isLoading: true);
  }

  BiometricService get _biometricService => ref.read(biometricServiceProvider);
  AuthRepository get _authRepository => ref.read(authRepositoryProvider);
  SecureStorageService get _storage => ref.read(secureStorageProvider);

  /// تحميل إعدادات البصمة الحالية وفحص دعم الجهاز
  Future<void> loadSettings() async {
    state = state.copyWith(isLoading: true);

    // قراءة التخزين الآمن قد تفشل على جهاز أُعيد ضبط مخزن مفاتيحه؛ لا نُبقي الشاشة
    // معلّقة على «جارٍ التحميل» أبداً.
    // A secure-storage read can fail on a handset whose keystore was reset; never leave the
    // screen pinned on "loading".
    try {
      final capability = await _biometricService.checkSupport();
      final isEnabled = await _storage.getBiometricEnabled();
      final deviceName = await DeviceIdHelper.getDeviceName();
      final platform = DeviceIdHelper.getPlatform();

      state = state.copyWith(
        deviceCapability: capability,
        isEnabled: isEnabled,
        isLoading: false,
        deviceName: deviceName,
        platform: platform,
      );
    } catch (_) {
      state = state.copyWith(isLoading: false);
    }
  }

  /// تفعيل أو تعطيل البصمة للمستخدم الحالي
  Future<bool> toggleBiometric(bool enable) async {
    state = state.copyWith(
      isLoading: true,
      errorMessage: () => null,
      successMessage: () => null,
    );

    if (enable) {
      // 1. فحص دعم الجهاز
      final capability = await _biometricService.checkSupport();
      if (capability == BiometricCapability.notSupported) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: () =>
              'هذا الجهاز لا يدعم المقاييس الحيوية (البصمة/التعرف على الوجه).',
        );
        return false;
      }
      if (capability == BiometricCapability.notEnrolled) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: () =>
              'لم يتم تسجيل أي بصمة في إعدادات الهاتف. يرجى إضافة بصمة في جهازك أولاً.',
        );
        return false;
      }

      // 2. التحقق من البصمة محلياً
      final authenticated = await _biometricService.authenticate(
        reason: 'يرجى تأكيد بصمتك لتفعيل تسجيل الدخول البيومتري',
      );
      if (!authenticated) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: () => 'تم إلغاء أو فشل التحقق من البصمة.',
        );
        return false;
      }

      // 3. جلب معرّف الجهاز واسمه
      final deviceToken = await DeviceIdHelper.getDeviceToken(storage: _storage);
      final deviceName = await DeviceIdHelper.getDeviceName();
      final platform = DeviceIdHelper.getPlatform();

      // 4. تسجيل البصمة في السيرفر عبر الـ API
      final result = await _authRepository.registerBiometric(
        deviceToken: deviceToken,
        deviceName: deviceName,
        platform: platform,
      );

      if (result.success) {
        // نجاح السيرفر ثم فشل التخزين المحلي (مخزن مفاتيح تالف) لا يُبقي الشاشة معلّقة
        // A server success followed by a local-storage failure must not leave the screen stuck.
        try {
          await _storage.saveBiometricEnabled(true);
          // المستخدم الحالي من الحالة أولاً، ثم النسخة المخزنة: حزمة مخزنة مفقودة كانت تُبقي
          // التفعيل ناجحاً على الشاشة بينما يفشل دخول البصمة لاحقاً بلا معرّف مستخدم.
          // The signed-in user first, the cached copy second: a missing cached blob used to
          // leave the toggle looking active while biometric sign-in had no user id.
          final user = ref.read(authNotifierProvider).user ??
              await _authRepository.getCachedUser();
          if (user != null) {
            await _storage.saveUserId(user.id);
          }

          ref.read(authNotifierProvider.notifier).refreshBiometricStatus();
        } catch (_) {
          state = state.copyWith(
            isLoading: false,
            errorMessage: () =>
                'تم تسجيل الجهاز على السيرفر، لكن تعذّر حفظ بياناته على هذا الجهاز. '
                'يرجى إعادة المحاولة.',
          );
          return false;
        }

        state = state.copyWith(
          isEnabled: true,
          isLoading: false,
          successMessage: () =>
              'تم تفعيل تسجيل الدخول بالبصمة بنجاح لهذا الجهاز.',
        );
        return true;
      }

      // الرسالة من المستودع: نص الخادم عند 409/422/500، ونص شبكي دقيق عند انتهاء المهلة —
      // بدل «فشل تسجيل البصمة على السيرفر» لكل سبب، وهي التي جعلت العطل غير قابل للتشخيص.
      // The repository supplies the message: the server's own on 409/422/500, an exact network
      // line on a timeout — instead of one "server failed" text for every cause.
      state = state.copyWith(
        isLoading: false,
        errorMessage: () => result.message,
      );
      return false;
    } else {
      // إلغاء تفعيل البصمة
      final success = await _authRepository.revokeBiometric();
      await _storage.saveBiometricEnabled(false);
      await _storage.clearBiometricData();

      ref.read(authNotifierProvider.notifier).refreshBiometricStatus();

      state = state.copyWith(
        isEnabled: false,
        isLoading: false,
        successMessage: () => 'تم إلغاء تفعيل تسجيل الدخول بالبصمة بنجاح.',
      );
      return success;
    }
  }

  /// مسح رسائل الحالة
  void clearStatus() {
    state = state.copyWith(
      errorMessage: () => null,
      successMessage: () => null,
    );
  }
}

/// مزود إعدادات المقاييس الحيوية
final biometricSettingsNotifierProvider =
    NotifierProvider<BiometricSettingsNotifier, BiometricSettingsState>(
  BiometricSettingsNotifier.new,
);
