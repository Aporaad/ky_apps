import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/utils/report_print_identity.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/repositories/api_config_repository.dart';
import 'api_config_state.dart';

/// مزود مستودع إعدادات الـ API
final apiConfigRepositoryProvider = Provider<ApiConfigRepository>((ref) {
  final storage = ref.watch(secureStorageProvider);
  return ApiConfigRepository(storage: storage);
});

/// إدارة حالة إعدادات الـ API وفحص الاتصال بالخادم
class ApiConfigNotifier extends Notifier<ApiConfigState> {
  int _localTestVersion = 0;
  int _internetTestVersion = 0;

  @override
  ApiConfigState build() {
    // تحميل الرابط النشط عند البداية
    Future.microtask(() => loadActiveUrl());
    return const ApiConfigState(
      activeApiUrl: ApiConstants.defaultBaseUrl,
      localApiUrl: ApiConstants.defaultLocalApiUrl,
      internetApiUrl: ApiConstants.defaultInternetApiUrl,
      isLoading: true,
    );
  }

  ApiConfigRepository get _repository => ref.read(apiConfigRepositoryProvider);
  DioClient get _dioClient => ref.read(dioClientProvider);

  /// تحميل العنوان النشط من الذاكرة المشفرة
  Future<void> loadActiveUrl() async {
    final localUrl = await _repository.getLocalApiUrl();
    final internetUrl = await _repository.getInternetApiUrl();
    final useLocal = await _repository.getUseLocalUrl();
    final activeUrl = useLocal ? localUrl : internetUrl;
    // مزامنة عنوان الـ DioClient
    _dioClient.setConnectionUrls(local: localUrl, internet: internetUrl);
    await _dioClient.setUseLocalUrl(useLocal);
    state = state.copyWith(
      activeApiUrl: activeUrl,
      localApiUrl: localUrl,
      internetApiUrl: internetUrl,
      useLocalUrl: useLocal,
      isLoading: false,
    );
  }

  /// فحص الاتصال بعنوان الـ API المدخل
  Future<ApiConnectionTestResult> testConnection(String url) async {
    state = state.copyWith(
      isTesting: true,
      testResult: () => null,
      errorMessage: () => null,
      successMessage: () => null,
    );

    final result = await _repository.testConnection(url);

    state = state.copyWith(
      isTesting: false,
      testResult: () => result,
    );

    return result;
  }

  Future<ApiConnectionTestResult> testLocalConnection(String url) =>
      _testEndpoint(url, local: true);

  Future<ApiConnectionTestResult> testInternetConnection(String url) =>
      _testEndpoint(url, local: false);

  Future<ApiConnectionTestResult> _testEndpoint(
    String url, {
    required bool local,
  }) async {
    final version = local ? ++_localTestVersion : ++_internetTestVersion;
    state = state.copyWith(
      isTesting: true,
      isTestingLocal: local ? true : null,
      isTestingInternet: local ? null : true,
      localTestResult: local ? () => null : null,
      internetTestResult: local ? null : () => null,
      errorMessage: () => null,
    );
    final result = await _repository.testConnection(url);

    final isCurrent = local
        ? version == _localTestVersion
        : version == _internetTestVersion;
    if (!isCurrent || !ref.mounted) return result;

    state = state.copyWith(
      isTesting: local ? state.isTestingInternet : state.isTestingLocal,
      isTestingLocal: local ? false : null,
      isTestingInternet: local ? null : false,
      localTestResult: local ? () => result : null,
      internetTestResult: local ? null : () => result,
    );
    return result;
  }

  /// حفظ رابط واحد فقط مع إبقاء الرابط الآخر كما هو محفوظ.
  Future<bool> saveEndpoint({
    required bool local,
    required String url,
  }) async {
    final normalized = ApiConfigRepository.normalizeUrl(url);
    final valid = normalized.startsWith('http://') ||
        normalized.startsWith('https://');
    if (!valid) {
      state = state.copyWith(
        errorMessage: () => 'يرجى إدخال رابط صالح يبدأ بـ http:// أو https://',
      );
      return false;
    }

    final previousUrl = local ? state.localApiUrl : state.internetApiUrl;
    final localUrl = local ? normalized : state.localApiUrl;
    final internetUrl = local ? state.internetApiUrl : normalized;
    if (localUrl.isEmpty || internetUrl.isEmpty) return false;

    state = state.copyWith(
      isSaving: true,
      errorMessage: () => null,
      successMessage: () => null,
    );
    try {
      await _repository.saveConnectionUrls(
        localUrl: localUrl,
        internetUrl: internetUrl,
      );
      _dioClient.setConnectionUrls(local: localUrl, internet: internetUrl);
      if (normalized != ApiConfigRepository.normalizeUrl(previousUrl)) {
        await _clearApiScopedState();
      }
      state = state.copyWith(
        localApiUrl: localUrl,
        internetApiUrl: internetUrl,
        activeApiUrl: state.useLocalUrl ? localUrl : internetUrl,
        isSaving: false,
        successMessage: () => 'تم حفظ الرابط بنجاح',
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isSaving: false,
        errorMessage: () => 'فشل حفظ الرابط: $e',
      );
      return false;
    }
  }

  /// حفظ وتطبيق رابط الـ API الجديد فورياً
  Future<bool> saveApiUrl(String newUrl) async {
    final normalized = ApiConfigRepository.normalizeUrl(newUrl);

    if (normalized.isEmpty || (!normalized.startsWith('http://') && !normalized.startsWith('https://'))) {
      state = state.copyWith(
        errorMessage: () => 'يرجى إدخال عنوان URL يبدأ بـ http:// أو https://',
      );
      return false;
    }

    state = state.copyWith(
      isSaving: true,
      errorMessage: () => null,
      successMessage: () => null,
    );

    try {
      await _repository.saveApiUrl(normalized);
      // تحديث العميل الموحد فورياً
      _dioClient.setConnectionUrls(
        local: state.localApiUrl,
        internet: normalized,
      );
      await _dioClient.setUseLocalUrl(false);
      await _clearApiScopedState();

      state = state.copyWith(
        activeApiUrl: normalized,
        isSaving: false,
        successMessage: () => 'تم حفظ وتفعيل رابط الـ API بنجاح',
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isSaving: false,
        errorMessage: () => 'فشل حفظ العنوان: $e',
      );
      return false;
    }
  }

  /// حفظ رابط الشبكة الداخلية ورابط الإنترنت وتطبيقهما فوراً.
  /// Save the local and internet endpoints and apply them immediately.
  Future<bool> saveConnectionUrls({
    required String localUrl,
    required String internetUrl,
  }) async {
    final local = ApiConfigRepository.normalizeUrl(localUrl);
    final internet = ApiConfigRepository.normalizeUrl(internetUrl);
    final validLocal =
        local.startsWith('http://') || local.startsWith('https://');
    final validInternet =
        internet.startsWith('http://') || internet.startsWith('https://');

    if (!validLocal || !validInternet) {
      state = state.copyWith(
        errorMessage: () => 'يجب أن يبدأ الرابطان بـ http:// أو https://',
      );
      return false;
    }

    state = state.copyWith(
      isSaving: true,
      errorMessage: () => null,
      successMessage: () => null,
    );

    try {
      await _repository.saveConnectionUrls(
        localUrl: local,
        internetUrl: internet,
      );
      _dioClient.setConnectionUrls(local: local, internet: internet);
      await _dioClient.setUseLocalUrl(state.useLocalUrl);
      final activeChanged = state.useLocalUrl
          ? local != state.localApiUrl
          : internet != state.internetApiUrl;
      if (activeChanged) await _clearApiScopedState();

      state = state.copyWith(
        activeApiUrl: state.useLocalUrl ? local : internet,
        localApiUrl: local,
        internetApiUrl: internet,
        isSaving: false,
        successMessage: () => 'تم حفظ رابطَي الـ API بنجاح',
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isSaving: false,
        errorMessage: () => 'فشل حفظ العناوين: $e',
      );
      return false;
    }
  }

  /// تفعيل أو إلغاء استخدام رابط الشبكة الداخلية مع حفظ الاختيار.
  /// Toggle the local-network endpoint and persist the choice.
  Future<bool> setUseLocalUrl(bool value) async {
    final changed = value != state.useLocalUrl;
    await _repository.saveUseLocalUrl(value);
    await _dioClient.setUseLocalUrl(value);
    if (changed) await _clearApiScopedState();
    state = state.copyWith(
      useLocalUrl: value,
      activeApiUrl: value ? state.localApiUrl : state.internetApiUrl,
    );
    return changed;
  }

  /// إعادة تعيين الرابط إلى الافتراضي
  Future<bool> resetToDefault() async {
    final changed = state.localApiUrl != ApiConstants.defaultLocalApiUrl ||
        state.internetApiUrl != ApiConstants.defaultInternetApiUrl ||
        state.useLocalUrl;
    state = state.copyWith(isSaving: true);
    try {
      await _repository.resetToDefault();
      await _repository.saveConnectionUrls(
        localUrl: ApiConstants.defaultLocalApiUrl,
        internetUrl: ApiConstants.defaultInternetApiUrl,
      );
      await _dioClient.setUseLocalUrl(false);
      _dioClient.setConnectionUrls(
        local: ApiConstants.defaultLocalApiUrl,
        internet: ApiConstants.defaultInternetApiUrl,
      );
      if (changed) await _clearApiScopedState();
      state = state.copyWith(
        activeApiUrl: ApiConstants.defaultBaseUrl,
        localApiUrl: ApiConstants.defaultLocalApiUrl,
        internetApiUrl: ApiConstants.defaultInternetApiUrl,
        useLocalUrl: false,
        isSaving: false,
        testResult: () => null,
        localTestResult: () => null,
        internetTestResult: () => null,
        successMessage: () => 'تمت استعادة الرابط الافتراضي بنجاح',
      );
      return changed;
    } catch (e) {
      state = state.copyWith(
        isSaving: false,
        errorMessage: () => 'فشل استعادة الرابط الافتراضي: $e',
      );
      return false;
    }
  }

  /// يمسح بيانات الخادم السابق ويزيل هوية التقارير قبل إعادة تركيب التطبيق
  /// Wipe the previous server state and report identity before the app tree is remounted.
  Future<void> _clearApiScopedState() async {
    await ref.read(secureStorageProvider).clearApiScopedData();
    AppPalette.resetToDefaults();
    ReportPrintIdentity.clear();
  }

  /// مسح رسائل الحالة ونتائج الفحص
  void clearStatus() {
    state = state.copyWith(
      errorMessage: () => null,
      successMessage: () => null,
      testResult: () => null,
    );
  }
}

/// المزود الرئيسي لإعدادات الـ API
final apiConfigNotifierProvider =
    NotifierProvider<ApiConfigNotifier, ApiConfigState>(ApiConfigNotifier.new);
