import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// خدمة التخزين الآمن لحفظ التوكن وبيانات الاعتماد المشفرة
/// Secure storage service to manage encrypted tokens and credentials
class SecureStorageService {
  final FlutterSecureStorage _storage;

  SecureStorageService([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(
                resetOnError: true,
              ),
              iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
            );

  static const String _tokenKey = 'ky_auth_token';
  static const String _userTypeKey = 'ky_user_type';
  static const String _userDataKey = 'ky_user_data';
  static const String _apiBaseUrlKey = 'ky_api_base_url';
  static const String _apiLocalUrlKey = 'ky_api_local_url';
  static const String _apiInternetUrlKey = 'ky_api_internet_url';
  static const String _apiUseLocalKey = 'ky_api_use_local';
  // مفاتيح المقاييس الحيوية
  static const String _biometricEnabledKey = 'ky_biometric_enabled';
  static const String _biometricUserIdKey = 'ky_biometric_user_id';
  // معرّف التثبيت العشوائي الذي يُشتق منه device_token — لا يُشتق من Build.ID لأنه
  // مشترك بين كل جهاز على نفس بناء أندرويد (وهو سبب رفض «مسجّل لمستخدم آخر»).
  // The random install id behind device_token — never Build.ID, which every device on the
  // same Android build shares (the cause of the "registered to another user" refusal).
  static const String _biometricDeviceIdKey = 'ky_biometric_device_id';
  // مفاتيح حالة IBAC — تُقرأ وحدها عند إعادة التشغيل فلا نفتح حزمة المستخدم كاملة لكل قرار حجب
  // IBAC state keys — read on their own after a restart, so gating never needs the whole user blob.
  static const String _permissionsKey = 'ky_user_permissions';
  static const String _isAdminKey = 'ky_is_admin';
  static const String _sessionExpiresAtKey = 'ky_session_expires_at';
  /// نفس الموعد لكن بوقت الجهاز — يقرؤه الحارس المحلي مباشرةً
  /// The same deadline expressed in device time — what the local watchdog actually compares against
  static const String _sessionDeadlineLocalKey = 'ky_session_deadline_local';
  // مفاتيح تهيئة التطبيق — على مستوى الجهاز، تبقى بعد تسجيل الخروج كالرابط المخصص
  // App-config keys — device-level, kept across logout just like the custom API URL.
  static const String _appConfigKey = 'ky_app_config'; // كاش JSON للتهيئة العامة
  static const String _appConfigSourceUrlKey = 'ky_app_config_source_url';
  static const String _appLogoPathKey = 'ky_app_logo_path'; // مسار ملف الشعار المحلي
  static const String _apiPasswordHashKey = 'ky_api_pw_hash'; // تجزئة محلية للاحتياط دون اتصال

  // تخطيط الواجهة الرئيسية — تفضيل مستخدم لا حالة جلسة: يبقى بعد الخروج، ويُفصل بحارس
  // `user_id` داخل البلوب نفسه، ويمسحه `purgeEverything` وحده.
  // Home layout — a user preference, not session state: survives logout, separated by the
  // `user_id` guard inside the blob, and wiped only by `purgeEverything`.
  static const String _homeLayoutKey = 'ky_home_layout';

  // آخر اسم مستخدم نجح تسجيله — تفضيل على مستوى الجهاز لا حالة جلسة: يبقى بعد الخروج
  // العادي وانتهاء الخمول والطرد بـ 401 حتى يُعبَّأ تلقائياً في شاشة الدخول، ويمسحه
  // `purgeEverything` أو زر المسح داخل الحقل وحدهما. لا يُضاف إلى `clearAll()` أبداً.
  // Last successfully signed-in username — a device-level preference, not session state: it
  // survives a normal logout, an idle timeout and a 401 eviction so the login screen can
  // prefill it. Only `purgeEverything` or the field's clear button removes it; never clearAll().
  static const String _lastUsernameKey = 'ky_last_username';

  // الطابعة الافتراضية للفواتير وقائمة الطابعات المعروفة — إعداد جهاز لا حالة جلسة:
  // تبقى بعد تسجيل الخروج وتبديل الفرع، ويمسحها `purgeEverything` وحده.
  // Default invoice printer and known printers list — device-level, not session state:
  // survive logout and branch switching; only `purgeEverything` removes them.
  static const String _defaultThermalPrinterKey = 'ky_default_thermal_printer';
  static const String _thermalPrintersKey = 'ky_thermal_printers';

  /// حفظ رمز الوصول (Token)
  Future<void> saveToken(String token) async {
    await _storage.write(key: _tokenKey, value: token);
  }

  /// قراءة رمز الوصول
  Future<String?> getToken() async {
    return await _storage.read(key: _tokenKey);
  }

  /// حذف رمز الوصول
  Future<void> deleteToken() async {
    await _storage.delete(key: _tokenKey);
  }

  /// حفظ نوع المستخدم (موظف / عميل)
  Future<void> saveUserType(String userType) async {
    await _storage.write(key: _userTypeKey, value: userType);
  }

  /// قراءة نوع المستخدم
  Future<String?> getUserType() async {
    return await _storage.read(key: _userTypeKey);
  }

  /// حفظ بيانات المستخدم بصيغة JSON
  Future<void> saveUserData(String json) async {
    await _storage.write(key: _userDataKey, value: json);
  }

  /// قراءة بيانات المستخدم المخزنة
  Future<String?> getUserData() async {
    return await _storage.read(key: _userDataKey);
  }

  /// حفظ عنوان ورابط الـ API المخصص
  Future<void> saveApiBaseUrl(String url) async {
    await _storage.write(key: _apiBaseUrlKey, value: url);
  }

  /// قراءة عنوان ورابط الـ API المخصص
  Future<String?> getApiBaseUrl() async {
    return await _storage.read(key: _apiBaseUrlKey);
  }

  /// حفظ رابط الـ API الداخلي والخارجي وتفضيل الاتصال الداخلي.
  /// Store both API URLs and the local-network preference.
  Future<void> saveApiLocalUrl(String url) async =>
      _storage.write(key: _apiLocalUrlKey, value: url);

  Future<String?> getApiLocalUrl() async => _storage.read(key: _apiLocalUrlKey);

  Future<void> saveApiInternetUrl(String url) async =>
      _storage.write(key: _apiInternetUrlKey, value: url);

  Future<String?> getApiInternetUrl() async =>
      _storage.read(key: _apiInternetUrlKey);

  Future<void> saveApiUseLocal(bool value) async =>
      _storage.write(key: _apiUseLocalKey, value: value ? '1' : '0');

  Future<bool> getApiUseLocal() async =>
      (await _storage.read(key: _apiUseLocalKey)) == '1';

  /// حذف عنوان ورابط الـ API المخصص (للعودة للافتراضي)
  Future<void> deleteApiBaseUrl() async {
    await _storage.delete(key: _apiBaseUrlKey);
  }

  // ── آخر اسم مستخدم (تعبئة تلقائية في شاشة الدخول) ─────────
  // Last username (login-screen autofill).

  /// حفظ اسم المستخدم بعد دخول ناجح — النص الفارغ يعني «لا شيء محفوظ» فيُحذف المفتاح
  /// Store the username after a successful sign-in; an empty text means "nothing saved".
  Future<void> saveLastUsername(String username) async {
    final value = username.trim();
    if (value.isEmpty) {
      await _storage.delete(key: _lastUsernameKey);
      return;
    }

    await _storage.write(key: _lastUsernameKey, value: value);
  }

  /// قراءة آخر اسم مستخدم محفوظ (null = لم يدخل أحد على هذا الجهاز بعد)
  /// Read the last saved username (null means nobody signed in on this device yet).
  Future<String?> getLastUsername() async {
    final value = await _storage.read(key: _lastUsernameKey);
    if (value == null) return null;

    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// حذف الاسم المحفوظ — لزر المسح داخل الحقل أو لمسح البيانات بالكامل
  /// Delete the saved username — the field's clear button, or a full data wipe.
  Future<void> deleteLastUsername() async {
    await _storage.delete(key: _lastUsernameKey);
  }

  /// مسح بيانات جلسة المستخدم المخزنة عند تسجيل الخروج مع الاحتفاظ بعنوان الـ API
  /// ومعه حالة IBAC: الصلاحيات تتبع الجلسة، وابقاؤها بعد الخروج يجعل الواجهة ترسم أقساماً
  /// للمستخدم التالي على هذا الجهاز قبل أن تُقرأ منحُه الفعلية.
  /// Clear the session data on logout, keeping the API URL. IBAC state goes too: cached grants
  /// would otherwise render the next user's screen before their real grants are read.
  Future<void> clearAll() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userTypeKey);
    await _storage.delete(key: _userDataKey);
    await _storage.delete(key: _permissionsKey);
    await _storage.delete(key: _isAdminKey);
    await _storage.delete(key: _sessionExpiresAtKey);
    await _storage.delete(key: _sessionDeadlineLocalKey);
    // لا نمسح بيانات البصمة عند الخروج حتى يستطيع المستخدم الدخول بها مجدداً
    // ولا آخر اسم مستخدم: الميزة كلها أن يظهر تلقائياً في شاشة الدخول التالية.
    // Biometric enrollment and the last username both survive: the first keeps fingerprint
    // sign-in working, the second is the whole point of the login-screen prefill.
  }

  /// مسح كل حالة مرتبطة بخادم API قبل الانتقال إلى فرع آخر، مع إبقاء إعدادات الجهاز العامة
  /// Clear all API-scoped state before switching branches while preserving device-wide settings.
  ///
  /// لا يجوز نقل جلسة أو صلاحيات أو تهيئة شركة من قاعدة بيانات إلى أخرى. يبقى معرّف تثبيت
  /// البصمة لأن تغييره يكسر عقد الخادم، بينما تُمسح عملية التسجيل نفسها حتى لا تُستخدم هوية
  /// مستخدم من الفرع السابق في الفرع الجديد.
  /// A session, grants, or company branding must never cross database boundaries. The install id
  /// remains because changing it breaks the server contract, but the enrollment is cleared so a
  /// user identity from the previous branch cannot be reused on the new one.
  Future<void> clearApiScopedData() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userTypeKey);
    await _storage.delete(key: _userDataKey);
    await _storage.delete(key: _permissionsKey);
    await _storage.delete(key: _isAdminKey);
    await _storage.delete(key: _sessionExpiresAtKey);
    await _storage.delete(key: _sessionDeadlineLocalKey);
    await _storage.delete(key: _biometricEnabledKey);
    await _storage.delete(key: _biometricUserIdKey);
    await _storage.delete(key: _appConfigKey);
    await _storage.delete(key: _appConfigSourceUrlKey);
    await _storage.delete(key: _homeLayoutKey);
  }

  // ── حالة الصلاحيات والجلسة (IBAC) ────────────────────────

  /// حفظ أكواد صلاحيات المستخدم الحالي بصيغة JSON
  /// Store the current user's permission codes as JSON.
  Future<void> savePermissions(List<String> codes) async {
    await _storage.write(key: _permissionsKey, value: jsonEncode(codes));
  }

  /// قراءة الأكواد المخزّنة؛ أي نص تالف يعني «لا صلاحيات» لا استثناءً
  /// Read the stored codes; corrupt text means "no permissions", never an exception.
  Future<List<String>> getPermissions() async {
    final raw = await _storage.read(key: _permissionsKey);
    if (raw == null || raw.trim().isEmpty) return const [];

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];

      return decoded
          .map((item) => item?.toString().trim() ?? '')
          .where((item) => item.isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      // التخزين الآمن قد يُبتر أو يُقرأ من إصدار قديم: الرفض الافتراضي أأمن من الانهيار
      // The secure blob can be truncated or written by an older build: deny, don't crash.
      return const [];
    }
  }

  /// حفظ صفة مدير النظام (قرار D1: تتجاوز جدول المنح في الخادم والواجهة معاً)
  /// Persist the system-admin flag (decision D1: it bypasses the grant table on both sides).
  Future<void> saveIsAdmin(bool isAdmin) async {
    await _storage.write(key: _isAdminKey, value: isAdmin ? '1' : '0');
  }

  /// قراءة صفة المدير — الغياب يعني false اتباعاً للرفض الافتراضي
  /// Read the admin flag; absence means false, keeping deny-by-default.
  Future<bool> getIsAdmin() async {
    final val = await _storage.read(key: _isAdminKey);
    return val == '1';
  }

  /// حفظ نهاية الجلسة الحالية كنص `YYYY-MM-DD HH:MM:SS` كما أرسلها الخادم
  /// Store the current session deadline exactly as the server sent it.
  Future<void> saveSessionExpiresAt(String? expiresAt) async {
    if (expiresAt == null || expiresAt.isEmpty) {
      await _storage.delete(key: _sessionExpiresAtKey);
      return;
    }

    await _storage.write(key: _sessionExpiresAtKey, value: expiresAt);
  }

  /// قراءة نص نهاية الجلسة (null = بلا نهاية معلومة)
  /// Read the stored deadline text (null means nothing was asserted).
  Future<String?> getSessionExpiresAt() async {
    return await _storage.read(key: _sessionExpiresAtKey);
  }

  /// حفظ موعد النهاية بوقت الجهاز (`toIso8601String` لوقت محلي بلا علامة منطقة)
  /// Store the deadline converted to device time, so the watchdog never compares two different clocks.
  Future<void> saveSessionDeadlineLocal(String? isoText) async {
    if (isoText == null || isoText.isEmpty) {
      await _storage.delete(key: _sessionDeadlineLocalKey);
      return;
    }

    await _storage.write(key: _sessionDeadlineLocalKey, value: isoText);
  }

  /// قراءة موعد النهاية بوقت الجهاز
  /// Read the device-clock deadline text.
  Future<String?> getSessionDeadlineLocal() async {
    return await _storage.read(key: _sessionDeadlineLocalKey);
  }

  /// حذف حالة IBAC وحدها عند فشل تحديث الصلاحيات بعد 401
  /// Drop only the IBAC state when a post-401 permission refresh fails.
  Future<void> clearPermissions() async {
    await _storage.delete(key: _permissionsKey);
    await _storage.delete(key: _isAdminKey);
    await _storage.delete(key: _sessionExpiresAtKey);
    await _storage.delete(key: _sessionDeadlineLocalKey);
  }

  // ── البصمة والمصادقة الحيوية ─────────────────────────────

  /// حفظ حالة تفعيل البصمة
  Future<void> saveBiometricEnabled(bool enabled) async {
    await _storage.write(
      key: _biometricEnabledKey,
      value: enabled ? '1' : '0',
    );
  }

  /// قراءة حالة تفعيل البصمة
  Future<bool> getBiometricEnabled() async {
    final val = await _storage.read(key: _biometricEnabledKey);
    return val == '1';
  }

  /// حفظ معرّف المستخدم لاستخدامه في تسجيل الدخول بالبصمة
  Future<void> saveUserId(int userId) async {
    await _storage.write(
      key: _biometricUserIdKey,
      value: userId.toString(),
    );
  }

  /// قراءة معرّف المستخدم المخزّن
  Future<int?> getUserId() async {
    final val = await _storage.read(key: _biometricUserIdKey);
    return val != null ? int.tryParse(val) : null;
  }

  /// مسح بيانات البصمة من التخزين المحلي (عند إلغاء التسجيل)
  Future<void> clearBiometricData() async {
    await _storage.delete(key: _biometricEnabledKey);
    await _storage.delete(key: _biometricUserIdKey);
  }

  /// معرّف التثبيت الذي يُشتق منه device_token
  /// The install id the device_token is derived from.
  ///
  /// يُولَّد مرة واحدة ويبقى بعد تسجيل الخروج وإلغاء البصمة: تغييره يقطع الربط على الخادم
  /// ويفرض إعادة تسجيل الجهاز بلا سبب.
  /// Generated once and kept across logout and revocation: changing it would break the
  /// server-side binding and force a pointless re-enrollment.
  Future<String?> getBiometricDeviceId() async {
    return await _storage.read(key: _biometricDeviceIdKey);
  }

  /// حفظ معرّف التثبيت — يُكتب عند أول تفعيل للبصمة فقط
  /// Persist the install id — written on the first biometric enrollment only.
  Future<void> saveBiometricDeviceId(String value) async {
    await _storage.write(key: _biometricDeviceIdKey, value: value);
  }

  /// مسح كافة البيانات تماماً من الذاكرة بما فيها عنوان الـ API
  Future<void> purgeEverything() async {
    await _storage.deleteAll();
  }

  // ── تهيئة التطبيق (الشعار/الألوان/بيانات الشركة) ─────────
  // App configuration (logo / colors / company info).

  /// حفظ كاش التهيئة العامة كنص JSON (تُطبَّق عند الإقلاع قبل الوصول للخادم)
  /// Persist the public config cache as JSON (applied at boot before the server is reached).
  Future<void> saveAppConfig(String json) async {
    await _storage.write(key: _appConfigKey, value: json);
  }

  /// قراءة كاش التهيئة (null = لا كاش بعد)
  /// Read the config cache (null means nothing cached yet).
  Future<String?> getAppConfig() async {
    return await _storage.read(key: _appConfigKey);
  }

  /// حذف كاش التهيئة
  /// Delete the config cache.
  Future<void> deleteAppConfig() async {
    await _storage.delete(key: _appConfigKey);
  }

  /// حفظ رابط الخادم الذي أُخذت منه تهيئة التطبيق
  /// Store the server URL that produced the cached app configuration.
  Future<void> saveAppConfigSourceUrl(String url) async {
    await _storage.write(key: _appConfigSourceUrlKey, value: url);
  }

  /// قراءة مصدر كاش تهيئة التطبيق
  /// Read the source URL of the cached app configuration.
  Future<String?> getAppConfigSourceUrl() async {
    return _storage.read(key: _appConfigSourceUrlKey);
  }

  /// حذف مصدر كاش تهيئة التطبيق
  /// Delete the cached app-configuration source URL.
  Future<void> deleteAppConfigSourceUrl() async {
    await _storage.delete(key: _appConfigSourceUrlKey);
  }

  /// حفظ المسار المطلق لملف الشعار المحفوظ محلياً على الجهاز
  /// Store the absolute path of the locally-saved logo file.
  Future<void> saveAppLogoPath(String path) async {
    await _storage.write(key: _appLogoPathKey, value: path);
  }

  /// قراءة مسار الشعار المحلي (null = استخدام الشعار الافتراضي من الأصول)
  /// Read the local logo path (null means fall back to the bundled asset).
  Future<String?> getAppLogoPath() async {
    return await _storage.read(key: _appLogoPathKey);
  }

  /// حذف مسار الشعار المحلي
  /// Delete the local logo path.
  Future<void> deleteAppLogoPath() async {
    await _storage.delete(key: _appLogoPathKey);
  }

  /// حفظ التجزئة المحلية (SHA-256) لكلمة سر إعدادات API للاستخدام دون اتصال
  /// Store the local SHA-256 fallback hash of the API-settings password for offline use.
  Future<void> saveApiPasswordHash(String hash) async {
    await _storage.write(key: _apiPasswordHashKey, value: hash);
  }

  /// قراءة التجزئة المحلية لكلمة سر إعدادات API
  /// Read the local API-settings password hash.
  Future<String?> getApiPasswordHash() async {
    return await _storage.read(key: _apiPasswordHashKey);
  }

  /// حذف التجزئة المحلية لكلمة سر إعدادات API
  /// Delete the local API-settings password hash.
  Future<void> deleteApiPasswordHash() async {
    await _storage.delete(key: _apiPasswordHashKey);
  }

  // ── الطابعة الحرارية الافتراضية (محلية على الجهاز) ───────
  // Default thermal printer (device-local).

  /// حفظ سجل الطابعة الافتراضية كـ JSON
  /// Persist the default printer record as JSON.
  Future<void> saveDefaultThermalPrinter(String json) async {
    await _storage.write(key: _defaultThermalPrinterKey, value: json);
  }

  /// قراءة سجل الطابعة الافتراضية (null = لا طابعة محددة)
  /// Read the default printer record (null means none selected).
  Future<String?> getDefaultThermalPrinter() async {
    return _storage.read(key: _defaultThermalPrinterKey);
  }

  /// حذف الطابعة الافتراضية
  /// Delete the default printer.
  Future<void> deleteDefaultThermalPrinter() async {
    await _storage.delete(key: _defaultThermalPrinterKey);
  }

  /// حفظ قائمة الطابعات المعروفة كـ JSON
  /// Persist the known printers list as JSON.
  Future<void> saveThermalPrinters(String json) async {
    await _storage.write(key: _thermalPrintersKey, value: json);
  }

  /// قراءة قائمة الطابعات المعروفة (null = لم يُحفظ شيء بعد)
  /// Read the known printers list (null means nothing saved yet).
  Future<String?> getThermalPrinters() async {
    return _storage.read(key: _thermalPrintersKey);
  }

  /// حذف قائمة الطابعات المعروفة
  /// Delete the known printers list.
  Future<void> deleteThermalPrinters() async {
    await _storage.delete(key: _thermalPrintersKey);
  }

  // ── مسودات إنشاء فواتير التفصيل ───────────────────────────
  // Cutting-bill creation drafts.
  //
  // مفاتيح جهازية لا حالة جلسة: مسودة فاتورة غير مكتملة تنجو من تسجيل الخروج
  // وانتهاء الخمول والطرد بـ 401، ويمسحها الحفظ النهائي الناجح أو حذف المستخدم
  // الصريح أو `purgeEverything` وحده. لا تُضاف إلى `clearAll()` أبداً.
  // Device-level, not session state: an unfinished bill survives logout, idle
  // expiry and a 401 eviction; only a successful final save, an explicit delete
  // or `purgeEverything` removes it. Never part of `clearAll()`.
  static const String _tailoringDraftPrefix = 'ky_tailoring_draft_';
  static const String _tailoringDraftIndexKey = 'ky_tailoring_draft_index';

  /// حفظ JSON مسودة واحدة بمفتاح معرّفها / store one draft's JSON by its id.
  Future<void> saveTailoringDraft(String draftId, String json) async {
    await _storage.write(key: '$_tailoringDraftPrefix$draftId', value: json);
  }

  /// قراءة JSON مسودة (null = لا توجد) / read a draft's JSON (null means none).
  Future<String?> getTailoringDraft(String draftId) async {
    return _storage.read(key: '$_tailoringDraftPrefix$draftId');
  }

  /// حذف مسودة واحدة / delete one draft.
  Future<void> deleteTailoringDraft(String draftId) async {
    await _storage.delete(key: '$_tailoringDraftPrefix$draftId');
  }

  /// حفظ فهرس المسودات / store the drafts index.
  Future<void> saveTailoringDraftIndex(String json) async {
    await _storage.write(key: _tailoringDraftIndexKey, value: json);
  }

  /// قراءة فهرس المسودات / read the drafts index.
  Future<String?> getTailoringDraftIndex() async {
    return _storage.read(key: _tailoringDraftIndexKey);
  }

  /// حذف فهرس المسودات / delete the drafts index.
  Future<void> deleteTailoringDraftIndex() async {
    await _storage.delete(key: _tailoringDraftIndexKey);
  }

  // ── تخطيط الواجهة الرئيسية (الاختصارات) ──────────────────
  // Home layout (shortcuts).

  /// حفظ تخطيط الرئيسية كنص JSON
  /// Persist the home layout as JSON text.
  Future<void> saveHomeLayout(String json) async {
    await _storage.write(key: _homeLayoutKey, value: json);
  }

  /// قراءة التخطيط المخزّن (null = لم يخصّص المستخدم بعد)
  /// Read the stored layout (null means the user has not customised yet).
  Future<String?> getHomeLayout() async {
    return await _storage.read(key: _homeLayoutKey);
  }

  /// حذف التخطيط — للعودة إلى أول تشغيل
  /// Delete the layout, returning to first run.
  Future<void> deleteHomeLayout() async {
    await _storage.delete(key: _homeLayoutKey);
  }
}

