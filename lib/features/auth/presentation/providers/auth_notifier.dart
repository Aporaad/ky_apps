import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:dm_app/core/storage/secure_storage_service.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/app_exception.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/notifications/notification_bootstrap.dart';
import '../../../../core/widgets/network_error_dialog.dart';
import '../../../../routing/app_router.dart';
import '../../../../core/utils/biometric_service.dart';
import '../../../../core/utils/device_id_helper.dart';
import '../../../../core/utils/permission_check.dart';
import '../../../../core/utils/report_print_identity.dart';
import '../../../../core/utils/session_clock.dart';
import '../../data/models/permission_snapshot_model.dart';
import '../../data/models/user_model.dart';
import '../../data/repositories/auth_repository.dart';
import 'permissions_notifier.dart';
import '../../../notifications/data/repositories/notification_repository.dart';

/// مزود خدمة التخزين الآمن
final secureStorageProvider = Provider<SecureStorageService>((ref) {
  return SecureStorageService();
});

/// مزود عميل Dio المركزي
final Provider<DioClient> dioClientProvider = Provider<DioClient>((ref) {
  final storage = ref.watch(secureStorageProvider);
  // يُلتقط العميل نفسه داخل callbacks. استخدام `ref.read(dioClientProvider)` هنا
  // يجعل المزوّد يعتمد على نفسه عند استدعاء callback بعد إنشائه.
  // Capture the client in callbacks. Reading `dioClientProvider` from its own callback
  // creates a forbidden self-dependency when the callback runs later.
  late final DioClient client;
  client = DioClient(
    storage: storage,
    onUnauthorized: () {
      ref.read(authNotifierProvider.notifier).handleUnauthorized();
    },
    // موعد الجلسة يصل من ترويسة كل رد، ويُبلَّغ للحارس المحلي في نفس اللحظة التي يجددها الخادم
    // The deadline arrives on every response and goes straight to the watchdog, in the same moment
    // the server slid it.
    onSessionDeadline: (deadline, serverNow) {
      ref
          .read(authNotifierProvider.notifier)
          .updateSessionDeadline(deadline, serverNow: serverNow);
    },
    onNetworkError: (message, requestOptions) {
      // مسارات الدخول تعرض خطأها داخل الشاشة نفسها، فلا نافذة منبثقة فوق نافذة التحميل
      // Sign-in paths show their error inline, so no popup sits over the loading dialog.
      final lowerPath = requestOptions.path.toLowerCase();
      if (lowerPath.contains('/auth/login') ||
          lowerPath.contains('/auth/biometric/login')) {
        return;
      }
      final ctx = rootNavigatorKey.currentContext;
      if (ctx == null) return;
      final method = requestOptions.method.toUpperCase();
      final canRetrySafely =
          method == 'GET' || method == 'HEAD' || method == 'OPTIONS';
      unawaited(
        NetworkErrorDialog.show(
          ctx,
          message:
              canRetrySafely
                  ? message
                  : '$message\n\nلم يُعَد إرسال العملية تلقائياً لتجنّب تكرارها. استخدم الإجراء الظاهر في الشاشة للتحقق من النتيجة أو المتابعة.',
          onRetry:
              canRetrySafely
                  ? () {
                    unawaited(
                      client.dio.fetch<dynamic>(requestOptions).catchError(
                        (_) => Response<dynamic>(requestOptions: requestOptions),
                      ),
                    );
                  }
                  : null,
        ),
      );
    },
  );
  return client;
});

/// مزود مستودع المصادقة
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final client = ref.watch(dioClientProvider);
  final storage = ref.watch(secureStorageProvider);
  return AuthRepository(client: client, storage: storage);
});

/// حالة المصادقة
///
/// تحمل أيضاً حالة IBAC (المنح وصفة المدير وموعد انتهاء الجلسة) لأن كل قرار حجب في الواجهة
/// يُبنى عليها؛ والخادم يرفض افتراضياً، فالغياب هنا يعني «لا وصول» لا «اسأل لاحقاً».
/// Auth state, extended with the IBAC facts every gating decision reads: grants, the admin flag,
/// and the session deadline. The server denies by default, so absence here means no access.
class AuthState {
  final bool isAuthenticated;
  final bool isLoading;
  final UserModel? user;
  final String selectedUserType; // 'employee' أو 'customer'
  final String? errorMessage;
  final BiometricCapability biometricCapability;
  final bool isBiometricEnabled;
  final bool isBiometricLoading;

  /// الأكواد الممنوحة فعلاً للمستخدم الحالي (فارغة قبل الدخول وبعد أي فشل)
  /// The codes actually granted to the current user (empty before sign-in and after any failure).
  final Set<String> permissions;

  /// صفة مدير النظام — تتجاوز جدول المنح في الخادم والواجهة معاً (قرار D1)
  /// System-admin flag: bypasses the grant table on both sides (decision D1).
  final bool isAdmin;

  /// نهاية الجلسة الحالية بوقت الجهاز؛ null = بلا موعد معلوم (جلسة قديمة أو تركات غير محدّدة)
  /// Current session deadline **on the device clock**; null means nothing was asserted about expiry.
  final DateTime? sessionExpiresAt;

  /// آخر اسم مستخدم نجح تسجيله على هذا الجهاز — لتعبئة حقل الدخول تلقائياً عند فتح التطبيق
  /// The last successfully signed-in username on this device, used to prefill the login field.
  final String? lastUsername;
  final bool requiresReauth;
  final String? reauthReason;

  const AuthState({
    this.isAuthenticated = false,
    this.isLoading = false,
    this.user,
    this.selectedUserType = 'employee',
    this.errorMessage,
    this.biometricCapability = BiometricCapability.notSupported,
    this.isBiometricEnabled = false,
    this.isBiometricLoading = false,
    this.permissions = const {},
    this.isAdmin = false,
    this.sessionExpiresAt,
    this.lastUsername,
    this.requiresReauth = false,
    this.reauthReason,
  });

  /// هل يملك المستخدم هذه الصلاحية؟ — نفس قواعد `PermissionResolver::can` حرفياً
  /// Does the user hold this permission? The same rules as the server resolver, literally.
  bool can(String code) =>
      canCode(granted: permissions, isAdmin: isAdmin, code: code);

  /// يملك واحدة على الأقل من الأكواد (القائمة الفارغة ترفض اتباعاً للرفض الافتراضي)
  /// Holds at least one code; an empty list denies, matching deny-by-default.
  bool canAny(Iterable<String> codes) =>
      canAnyCode(granted: permissions, isAdmin: isAdmin, codes: codes);

  /// يملك كل الأكواد — للعمليات التي تحتاج صلاحيتين معاً (عرض + تصدير مثلاً)
  /// Holds every code, for actions that need two grants at once (view + export, say).
  bool canAll(Iterable<String> codes) =>
      canAllCode(granted: permissions, isAdmin: isAdmin, codes: codes);

  /// هل القسم ظاهر؟ الأقسام بلا صلاحية قسم (كالإعدادات المحلية) تظهر دائماً
  /// Is this section visible? Sections without a section-level permission (local settings) always are.
  bool canSeeSection(String? code) => code == null || can(code);

  AuthState copyWith({
    bool? isAuthenticated,
    bool? isLoading,
    UserModel? user,
    String? selectedUserType,
    // تبقى الدلالة القديمة: كل تحديث للحالة يمسح الخطأ ما لم يُرسل خطأ جديد صراحة
    // Kept as before: any state change clears the error unless a new one is supplied.
    String? errorMessage,
    BiometricCapability? biometricCapability,
    bool? isBiometricEnabled,
    bool? isBiometricLoading,
    Set<String>? permissions,
    bool? isAdmin,
    // الحقل الجديد وحده يحتاج خدعة الإغلاق: تمرير null معناه «امسح الموعد» لا «أبقِ القديم»
    // Only the new field needs the closure trick: passing null must clear it, not keep the old one.
    DateTime? Function()? sessionExpiresAt,
    // نفس الخدعة لاسم المستخدم: زر المسح يجب أن يستطيع تصفيره صراحةً
    // The same trick for the username: the clear button must be able to null it explicitly.
    String? Function()? lastUsername,
    bool? requiresReauth,
    String? Function()? reauthReason,
  }) {
    return AuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      isLoading: isLoading ?? this.isLoading,
      user: user ?? this.user,
      selectedUserType: selectedUserType ?? this.selectedUserType,
      errorMessage: errorMessage,
      biometricCapability: biometricCapability ?? this.biometricCapability,
      isBiometricEnabled: isBiometricEnabled ?? this.isBiometricEnabled,
      isBiometricLoading: isBiometricLoading ?? this.isBiometricLoading,
      permissions: permissions ?? this.permissions,
      isAdmin: isAdmin ?? this.isAdmin,
      sessionExpiresAt:
          sessionExpiresAt != null ? sessionExpiresAt() : this.sessionExpiresAt,
      lastUsername: lastUsername != null ? lastUsername() : this.lastUsername,
      requiresReauth: requiresReauth ?? this.requiresReauth,
      reauthReason: reauthReason != null ? reauthReason() : this.reauthReason,
    );
  }

  /// تطبيق لقطة صلاحيات على الحالة — المسار الوحيد الذي يكتب هذا الثالوث
  /// Apply an IBAC snapshot to the state — the only path that writes this trio of fields.
  ///
  /// `deadlineOverride` يُمرَّر من استعادة القرص: اللقطة تحمل نص الخادم، والحارس يحتاج الوقت
  /// بساعة الجهاز، فيُمرَّر المحسوب مسبقاً بدل إعادة تفسير النص الخام.
  /// `deadlineOverride` comes from the disk restore: the snapshot carries the server's text, while the
  /// watchdog needs device time, so the already-converted value wins over re-reading the raw text.
  AuthState withPermissions(
    PermissionSnapshot snapshot, {
    DateTime? deadlineOverride,
  }) {
    return copyWith(
      permissions: snapshot.permissions.toSet(),
      isAdmin: snapshot.isAdmin,
      sessionExpiresAt:
          () =>
              deadlineOverride ??
              SessionClock.resolve(deadlineText: snapshot.sessionExpiresAt),
    );
  }
}

/// تحويل نص تاريخ الخادم إلى وقت، مع إلغاء إزاحة الساعتين إن وُجد مرجع لها
/// Parse the server's date text into device time, cancelling the clock skew when a reference exists
///
/// يُلجأ إلى `SessionClock.resolve` مباشرة: مع `X-Server-Now` تُحسب الإزاحة في لحظة الردّ،
/// وبدونِها (خادم أقدم لم يُنشر له التصحيح بعد) يُفترض تطابق الساعتين كما كان السلوك القديم.
/// Everything goes through `SessionClock.resolve`: with `X-Server-Now` the offset is measured at the
/// instant of the response; without it (an older API build) the clocks are assumed to agree.
DateTime? _resolveDeadline(String? raw, [String? serverNow]) =>
    SessionClock.resolve(deadlineText: raw, serverNowText: serverNow);

/// اسم المستخدم الذي يُحفظ لتعبئة حقل الدخول — قاعدة واحدة يقرأها كل مسار دخول
/// The username that gets remembered for the login prefill — one rule shared by every sign-in path.
///
/// الاسم الرسمي العائد من الخادم يفوز لأنه ما يطابقه استعلام الدخول فعلياً (`USER_NAME_EN` أولاً)،
/// بينما ما كتبه المستخدم قد يكون الاسم العربي أو معرّفه الرقمي. وإن عاد الرسمي فارغاً يُستخدم
/// المدخل كما هو، ومسافات فقط تعني «لا شيء يُحفظ».
/// The canonical name from the server wins because that is what the login query matches first
/// (`USER_NAME_EN`), while what the user typed may be the Arabic name or a numeric id. When the
/// canonical value is empty the typed input is kept, and whitespace alone means nothing to save.
String? usernameToRemember({
  required String? canonical,
  required String typed,
}) {
  final official = canonical?.trim() ?? '';
  if (official.isNotEmpty) return official;

  final entered = typed.trim();
  return entered.isEmpty ? null : entered;
}

/// إدارة حالة المصادقة عبر Riverpod Notifier الحديث
class AuthNotifier extends Notifier<AuthState> with WidgetsBindingObserver {
  /// دورية فحص الموعد — لا طلب شبكة فيها: أي استعلام يمدّد الجلسة عند الخادم فيُبطل الخمول
  /// Watchdog cadence — deliberately network-free: any probe would renew the session server-side
  ///
  /// المهلة نفسها بالساعات، ففحص كل نصف دقيقة يكفي للإخراج «فوراً» دون أن يستهلك شيئاً؛ وزيادته
  /// دقةً لا تُقدم سوى ثوانٍ على قرار لا يتخذه إلا الخادم في النهاية.
  /// The idle window is measured in hours, so a 30-second tick is immediate enough to be honest
  /// while costing nothing; finer ticks would only shave seconds off a call the server still makes.
  static const Duration _watchdogInterval = Duration(seconds: 30);
  static const Duration _activeInteractionWindow = Duration(minutes: 5);
  static const Duration _keepaliveLeadTime = Duration(minutes: 2);

  Timer? _sessionWatchdog;
  DateTime? _lastUserActivityAt;
  bool _isRefreshingSession = false;
  bool _isCheckingRestoredSession = false;
  bool _isLifecycleObserverAttached = false;

  @override
  AuthState build() {
    // فحص حالة الدخول ودعم البصمة في أول بناء
    Future.microtask(() => checkAuthStatus());

    // حارس واحد living مع المزوّد: يُلغى عند انتهائه فلا يبقى مؤقّت بعد `ProviderScope` مغلق
    // One guard living with the provider: cancelled on dispose, so no timer outlives the scope.
    _sessionWatchdog?.cancel();
    _sessionWatchdog = Timer.periodic(
      _watchdogInterval,
      (_) => _enforceDeadline(),
    );
    _attachLifecycleObserver();
    _attachFocusListener();
    ref.onDispose(() {
      _sessionWatchdog?.cancel();
      if (_isLifecycleObserverAttached) {
        WidgetsBinding.instance.removeObserver(this);
        _isLifecycleObserverAttached = false;
      }
      _detachFocusListener();
    });

    return const AuthState(isLoading: true);
  }

  void _attachLifecycleObserver() {
    if (_isLifecycleObserverAttached) return;
    try {
      WidgetsBinding.instance.addObserver(this);
      _isLifecycleObserverAttached = true;
    } catch (_) {
      _isLifecycleObserverAttached = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed ||
        !this.state.isAuthenticated ||
        _isCheckingRestoredSession) {
      return;
    }

    unawaited(_validateSessionOnResume());
  }

  Future<void> _validateSessionOnResume() async {
    if (!state.isAuthenticated || _isCheckingRestoredSession) return;

    final deadline = state.sessionExpiresAt;
    if (_deadlinePassed(deadline)) {
      forceLogout(
        reason: AppException.sessionExpiredMessage,
        explicit: true,
      );
      return;
    }

    _isCheckingRestoredSession = true;
    try {
      await ref.read(dioClientProvider).dio.get(ApiConstants.me);
    } on DioException catch (error) {
      if (AppException.from(error).requiresReauthentication) {
        forceLogout(
          reason: AppException.sessionExpiredMessage,
          explicit: true,
        );
      }
    } catch (_) {
      // عطل الشبكة عند العودة لا يثبت انتهاء الجلسة؛ يظل القرار للخادم عند الطلب التالي.
    } finally {
      _isCheckingRestoredSession = false;
    }
  }

  void _attachFocusListener() {
    try {
      FocusManager.instance.addListener(_onFocusChanged);
    } catch (_) {}
  }

  void _detachFocusListener() {
    try {
      FocusManager.instance.removeListener(_onFocusChanged);
    } catch (_) {}
  }

  void _onFocusChanged() {
    recordUserActivity();
  }

  /// تسجيل تفاعل المستخدم مع الواجهة (لمس/تركيز حقول) حتى لا يُطرد أثناء إدخال البيانات
  /// Record UI interaction (pointer/focus) so an actively typing user is not evicted mid-form.
  void recordUserActivity() {
    if (!state.isAuthenticated) return;
    _lastUserActivityAt = DateTime.now();
  }

  AuthRepository get _repository => ref.read(authRepositoryProvider);
  SecureStorageService get _storage => ref.read(secureStorageProvider);
  BiometricService get _biometricService => BiometricService();

  /// استقبال موعد الجلسة من ترويسة الخادم وتحديث الحارس المحلي به
  /// Take the session deadline from the server header and re-arm the local watchdog with it.
  ///
  /// لا يُقارن الحارس بموعد تسجيل الدخول لأن الخادم يجدّد `EXPIRES_AT` انزلاقياً مع كل طلب ناجح،
  /// فذلك الموعد القديم يطرد مستخدماً نشيطاً بعد مهلة واحدة من دخوله. والتخزين يأتي هنا أيضاً حتى
  /// يبقى الموعد صحيحاً لو أُغلق التطبيق ثم فُتح وهو ما زال خاملًا.
  /// The guard must not fall back to the sign-in time: the server slides EXPIRES_AT on every request,
  /// so the stale value would evict an active user after one idle window. It is persisted here too, so
  /// the deadline is still correct when the app closes and reopens while the session idles.
  ///
  /// يُخزَّن الموعد بصيغتين: نصّ الخادم الخام (للعرض وللتوافق مع الإصدارات السابقة) ووقت الجهاز
  /// المحسوب (وهو ما يقرؤه الحارس بعد إعادة التشغيل). الثاني هو التصحيح: بدونه كان أي اختلاف بين
  /// ساعة أوراكل (+03:00) وساعة الجهاز يقرر مصير الجلسة.
  /// Two forms are stored: the server's raw text (display + backward compatibility) and the converted
  /// device time — which is what the watchdog reads after a restart. The second is the correction:
  /// without it, any disagreement between the Oracle clock and the device clock decided the session.
  void updateSessionDeadline(String raw, {String? serverNow}) {
    final deadline = _resolveDeadline(raw, serverNow);
    if (deadline == null || !state.isAuthenticated) return;

    if (state.sessionExpiresAt == deadline) return;

    state = state.copyWith(sessionExpiresAt: () => deadline);
    unawaited(_persistDeadlines(raw, deadline));
  }

  /// حفظ صيغتي الموعد معاً — مسار كتابة واحد حتى لا تتباعد النسخة الخام عن المحوَّلة
  /// Persist both deadline forms through one path so the raw text and the converted time diverge never.
  Future<void> _persistDeadlines(String raw, DateTime deviceDeadline) async {
    await _storage.saveSessionExpiresAt(raw.trim());
    await _storage.saveSessionDeadlineLocal(deviceDeadline.toIso8601String());
  }

  /// انتهى الموعد؟ — الفحص الوحيد المستخدم من الحارس ومن فحص البداية
  /// Has the deadline passed? The single check used by both the watchdog and the startup probe.
  bool _deadlinePassed(DateTime? deadline) =>
      deadline != null && !DateTime.now().isBefore(deadline);

  /// إن انتهت الجلسة فالخروج الآن، لا عند أول طلب — إلا إذا كان المستخدم نشطاً في الواجهة
  /// If the session is over, sign out now — unless the user is actively interacting with the UI.
  void _enforceDeadline() {
    if (!state.isAuthenticated) return;
    final deadline = state.sessionExpiresAt;
    if (deadline == null) return;

    final now = DateTime.now();
    final lastActivity = _lastUserActivityAt;
    final recentlyActive =
        lastActivity != null &&
        now.difference(lastActivity) < _activeInteractionWindow;
    final approachingDeadline =
        !now.isBefore(deadline.subtract(_keepaliveLeadTime));

    if (recentlyActive && approachingDeadline) {
      unawaited(_keepSessionAlive());
      return;
    }

    if (state.requiresReauth) return;
    if (!_deadlinePassed(deadline)) return;

    requestReauth(
      reason:
          'انتهت صلاحية الجلسة، يرجى إعادة تسجيل الدخول للمتابعة دون فقدان بياناتك',
    );
  }

  Future<void> _keepSessionAlive() async {
    if (_isRefreshingSession || !state.isAuthenticated) return;
    _isRefreshingSession = true;
    try {
      await ref.read(dioClientProvider).dio.get(ApiConstants.me);
    } catch (_) {
      // خطأ شبكة عابر أثناء الإدخال لا يطرد المستخدم؛ 401 الحقيقي يمر عبر ErrorInterceptor.
    } finally {
      _isRefreshingSession = false;
    }
  }

  /// تحديث حالة ودعم البصمة
  Future<void> refreshBiometricStatus() async {
    final capability = await _biometricService.checkSupport();
    final isEnabled = await _storage.getBiometricEnabled();
    state = state.copyWith(
      biometricCapability: capability,
      isBiometricEnabled: isEnabled,
    );
  }

  /// التحقق من حالة تسجيل الدخول عند بدء التطبيق
  /// Check the sign-in state on app start.
  ///
  /// الصلاحيات تُستعاد من التخزين الآمن فوراً حتى تُرسم الأقسام بلا انتظار الشبكة، ثم يتكفّل
  /// `PermissionsNotifier` بتحديثها من الخادم حالما يُستهلك أول مرة.
  /// Grants come back from secure storage immediately so sections render without waiting on the
  /// network; `PermissionsNotifier` then refreshes them from the server on first use.
  ///
  /// الحارس يقرأ وقت الجهاز المحفوظ لا نصّ الخادم: النص القديم كان يُفسَّر بساعة الجهاز مباشرةً
  /// فأي انحراف بينهما يطرد المستخدم عند أول نبضة أو يُبقيه بعد الموعد.
  /// The watchdog reads the stored device time, not the server's text: interpreting raw server text on
  /// the device clock meant any skew either evicted the user on the first tick or kept them past it.
  Future<void> checkAuthStatus() async {
    // تحميل وتهيئة رابط الـ API المخصص من الذاكرة المشفرة
    final client = ref.read(dioClientProvider);
    await client.initializeBaseUrl();

    await refreshBiometricStatus();

    // آخر اسم مستخدم محفوظ على الجهاز — يُقرأ هنا لا في شاشة الدخول، لأن شاشة البداية تنتظر
    // ثانيتين قبل الانتقال، فتصل القيمة إلى الحقل متزامنةً بلا وميض «فارغ ثم يُملأ».
    // The remembered username is read here rather than in the login screen: the splash waits two
    // seconds before handing over, so the value reaches the field synchronously, with no flicker.
    final lastUsername = await _storage.getLastUsername();

    final loggedIn = await _repository.isLoggedIn();
    if (loggedIn) {
      final cachedUser = await _repository.getCachedUser();
      final snapshot = await _repository.restorePermissions();

      // هوية الطابع تُستعاد مع الجلسة: تذييل التقارير يحتاج الاسم حتى قبل أي طلب شبكة
      // The printing identity comes back with the session: report footers need the name even
      // before any network request has been made.
      ReportPrintIdentity.set(cachedUser?.displayName);

      // تدرّج آمن: موعد بوقت الجهاز إن وُجد، وإلا نصّ الخادم كما كان (تنصيب قديم أو تركة بلا تحويل)
      // Safe gradation: a device-clock deadline when stored, otherwise the raw server text as before
      final localDeadline = _resolveDeadline(
        await _storage.getSessionDeadlineLocal(),
      );
      final restoredDeadline =
          localDeadline ?? _resolveDeadline(snapshot.sessionExpiresAt);

      state = AuthState(
        isAuthenticated: true,
        isLoading: false,
        user: cachedUser,
        // اختيار نوع المستخدم على شاشة الدخول يبقى كما هو: إعادة البناء من الصفر كانت
        // تعيده إلى «موظف» وتمسح ما اختاره المستخدم قبل اكتمال الفحص
        // The login screen's user-type choice survives: rebuilding from scratch reset it to
        // 'employee' and discarded whatever was picked before this check finished.
        selectedUserType: state.selectedUserType,
        biometricCapability: state.biometricCapability,
        isBiometricEnabled: state.isBiometricEnabled,
        lastUsername: lastUsername,
      ).withPermissions(snapshot, deadlineOverride: restoredDeadline);

      // انتهت أثناء إغلاق التطبيق؟ تُغلق محلياً قبل أي طلب: الموعد استُعيد من التخزين المشفّر،
      // وانتظار 401 يعني رسم البوابة كاملة ثم إسقاطها
      // A session that expired while the app was closed ends here, before any request: the deadline
      // came back from secure storage, and waiting for a 401 would draw the whole portal first.
      if (_deadlinePassed(state.sessionExpiresAt)) {
        forceLogout(
          reason: AppException.sessionExpiredMessage,
          explicit: true,
        );
        return;
      }

      // فحص شبكي خفيف (/auth/me بمهلة 7 ثوانٍ) لاكتشاف التوكن المُلغى خادميًا قبل رسم البوابة
      // Light /auth/me probe (7s timeout) to catch server-revoked tokens before drawing the portal.
      if (state.isAuthenticated) {
        _isCheckingRestoredSession = true;
        try {
          await client.dio.get(
            ApiConstants.me,
            options: Options(
              sendTimeout: const Duration(seconds: 7),
              receiveTimeout: const Duration(seconds: 7),
            ),
          );
        } on DioException catch (e) {
          final appErr = AppException.from(e);
          if (appErr.requiresReauthentication) {
            forceLogout(
              reason: AppException.sessionExpiredMessage,
              explicit: true,
            );
            return;
          }
          // فشل شبكة مؤقت: نُبقي الجلسة المحلية ونرسم البوابة من الكاش
        } catch (_) {}
        finally {
          _isCheckingRestoredSession = false;
        }
      }

      // جلسة حيّة بلا أي منح على القرص؟ تُطلَب مزامنة فوراً بدل رسم بوابة نصف فارغة.
      // الحالة متوقعة فقط على تنصيبات قديمة لم تكتب المنح إطلاقاً؛ والتوصيف المعتمَد: فشل
      // التحقق يُنهي الجلسة إلى شاشة الدخول، لا يترك واجهة صامتة على «الإعدادات».
      // A live session with no grants on disk syncs at once instead of painting a hollow portal.
      // Only older builds can land here (they never persisted grants); the accepted policy sends a
      // failed verification to the login screen rather than leaving a silent settings-only UI.
      if (state.isAuthenticated &&
          !state.isAdmin &&
          state.permissions.isEmpty) {
        unawaited(ref.read(permissionsNotifierProvider.notifier).refresh());
      }
    } else {
      // لا جلسة — لا هوية طابع: التذييل يطبع سطره بلا «بواسطة» بدل اسمٍ من جلسة سابقة
      // No session, no printing identity: the footer omits «بواسطة» rather than crediting a
      // previous one.
      ReportPrintIdentity.clear();
      state = state.copyWith(
        isAuthenticated: false,
        isLoading: false,
        permissions: const {},
        isAdmin: false,
        sessionExpiresAt: () => null,
        // الاسم المحفوظ يبقى ظاهراً في شاشة الدخول حتى لو لم تكن هناك جلسة
        // The remembered username stays available to the login screen even with no session.
        lastUsername: () => lastUsername,
      );
    }
  }

  /// تطبيق حالة IBAC القادمة من الخادم على حالة المصادقة — الكاتب الوحيد لهذا الثالوث
  /// Apply a server-side IBAC snapshot to the auth state; the only writer of those three fields.
  ///
  /// يُحفظ موعد الجلسة الحالي: الترويسة مرّت بالفعل عبر `updateSessionDeadline` وحوّلت الإزاحة،
  /// أما حقل `session_expires_at` داخل اللقطة فنصّ خام على ساعة أوراكل — استبداله كان يفسد
  /// التصحيح ويعيد الطرد المبكّر.
  /// The current deadline is preserved: the header already went through `updateSessionDeadline` and
  /// had its offset removed, while the snapshot's own field is raw Oracle-clock text — letting it win
  /// would undo the correction and bring the early eviction back.
  void applyPermissions(PermissionSnapshot snapshot) {
    state = state.withPermissions(
      snapshot,
      deadlineOverride: state.sessionExpiresAt,
    );
  }

  /// إسقاط الصلاحيات محلياً (خروج، 401، أو فشل تحديث مؤكد)
  /// Drop the local grants: logout, a 401, or a refresh that reported nothing.
  void clearPermissions() {
    state = state.copyWith(
      permissions: const {},
      isAdmin: false,
      sessionExpiresAt: () => null,
    );
  }

  /// تغيير نوع المستخدم المختار (موظف / عميل)
  void setUserType(String type) {
    state = state.copyWith(selectedUserType: type, errorMessage: null);
  }

  /// تنفيذ عملية تسجيل الدخول العادي
  Future<bool> login({
    required String username,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      final response = await _repository.login(
        username: username,
        password: password,
        userType: state.selectedUserType,
      );

      if (response.success && response.user != null) {
      await refreshBiometricStatus();
      // الاسم يُحفظ بعد النجاح فقط: محاولة فاشلة لا تُبدّل ما هو محفوظ على الجهاز
      // The name is remembered only after success: a failed attempt never overwrites the stored one.
      final remembered = await _rememberUsername(
        canonical: response.user!.username,
        typed: username,
      );
      // من طبع بعد هذه اللحظة يُنسب إليه — الاسم العائد من الخادم لا ما كُتب في الحقل
      // Whoever prints from now on is credited with the server's name, not the field input.
      ReportPrintIdentity.set(response.user!.displayName);
      _lastUserActivityAt = DateTime.now();
      state = state
          .copyWith(
            isAuthenticated: true,
            isLoading: false,
            user: response.user,
            errorMessage: null,
            lastUsername: () => remembered,
            requiresReauth: false,
            reauthReason: () => null,
          )
          .withPermissions(_snapshotFrom(response.user!));
      await _registerPushDevice();
      return true;
      } else {
        state = state.copyWith(
          isAuthenticated: state.requiresReauth ? state.isAuthenticated : false,
          isLoading: false,
          errorMessage: response.message,
        );
        return false;
      }
    } catch (_) {
      // استثناء غير متوقع لا يترك الحالة عالقة في «جارٍ التحميل»
      // An unexpected exception never leaves the state stuck in loading.
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'تعذر الاتصال بالسيرفر، يرجى المحاولة لاحقاً',
      );
      return false;
    }
  }

  /// تسجيل الدخول بالمقاييس الحيوية (البصمة / التعرف على الوجه)
  Future<bool> loginWithBiometric() async {
    state = state.copyWith(isBiometricLoading: true, errorMessage: null);

    final isEnabled = await _storage.getBiometricEnabled();
    if (!isEnabled) {
      state = state.copyWith(
        isBiometricLoading: false,
        errorMessage: 'لم يتم تفعيل تسجيل الدخول بالبصمة على هذا الجهاز',
      );
      return false;
    }

    final userId = await _storage.getUserId();
    if (userId == null) {
      state = state.copyWith(
        isBiometricLoading: false,
        errorMessage: 'يرجى تسجيل الدخول أولاً وتفعيل البصمة من شاشة الإعدادات',
      );
      return false;
    }

    // التحقق المحلي على الهاتف
    final authenticated = await _biometricService.authenticate(
      reason: 'يرجى تأكيد بصمتك لتسجيل الدخول إلى النظام',
    );
    if (!authenticated) {
      state = state.copyWith(isBiometricLoading: false);
      return false;
    }

    // استخراج معرّف الجهاز المشفر — من معرّف التثبيت المحفوظ لا من Build.ID
    // The device token comes from the stored install id, never from Build.ID.
    final deviceToken = await DeviceIdHelper.getDeviceToken(storage: _storage);

    final response = await _repository.biometricLogin(
      userId: userId,
      deviceToken: deviceToken,
      userType: state.selectedUserType,
    );

    if (response.success && response.user != null) {
      // دخول بالبصمة لا يمر بحقل الاسم، لكن الاسم المحفوظ يجب أن يبقى مطابقاً لصاحب الجلسة
      // Biometric sign-in skips the username field, yet the stored name must still match the
      // account that just signed in — otherwise the next login prefills the previous user.
      final remembered = await _rememberUsername(
        canonical: response.user!.username,
        typed: '',
      );
      // الدخول بالبصمة يثبّت هوية الطابع كالدخول العادي تمامًا
      // Biometric sign-in fixes the printing identity exactly like a password login.
      ReportPrintIdentity.set(response.user!.displayName);
      _lastUserActivityAt = DateTime.now();
      state = state
          .copyWith(
            isAuthenticated: true,
            isLoading: false,
            isBiometricLoading: false,
            user: response.user,
            errorMessage: null,
            lastUsername: () => remembered,
            requiresReauth: false,
            reauthReason: () => null,
          )
          .withPermissions(_snapshotFrom(response.user!));
      await _registerPushDevice();
      return true;
    } else {
      // قد يكون الخادم رفض التوكن لأن معرّف التثبيت تغيّر (تحديث التطبيق) أو أُلغي
      // التسجيل من جهاز آخر؛ المستودع يمسح الحالة المحلية حينها، فنعيد قراءتها كي يختفي الزر.
      // The server may have rejected the token because the install id changed (app update)
      // or the enrollment was revoked elsewhere; the repository clears local state then, so
      // reread it to hide the fingerprint button instead of promising a login that cannot work.
      await refreshBiometricStatus();
      state = state.copyWith(
        isAuthenticated: state.requiresReauth ? state.isAuthenticated : false,
        isLoading: false,
        isBiometricLoading: false,
        errorMessage: response.message,
      );
      return false;
    }
  }

  /// يسجل توكن FCM بعد المصادقة؛ الفشل لا يمنع الدخول إلى النظام.
  /// Register the FCM token after authentication; failures never block sign-in.
  Future<void> _registerPushDevice() async {
    if (!NotificationBootstrap.firebaseReady) return;
    try {
      final messaging = FirebaseMessaging.instance;
      final permission = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (permission.authorizationStatus == AuthorizationStatus.denied) return;
      final fcmToken = await messaging.getToken();
      if (fcmToken == null || fcmToken.isEmpty) return;
      final deviceToken = await DeviceIdHelper.getDeviceToken(
        storage: _storage,
      );
      final deviceName = await DeviceIdHelper.getDeviceName();
      final repository = NotificationRepository(
        ref.read(dioClientProvider).dio,
      );
      await repository.registerDevice(
        deviceToken: deviceToken,
        fcmToken: fcmToken,
        platform: DeviceIdHelper.getPlatform(),
        deviceName: deviceName,
      );
      messaging.onTokenRefresh.listen((token) async {
        await repository.registerDevice(
          deviceToken: deviceToken,
          fcmToken: token,
          platform: DeviceIdHelper.getPlatform(),
          deviceName: deviceName,
        );
      });
    } catch (_) {
      // Firebase أو الشبكة غير متاحين: يبقى تسجيل الدخول واستخدام التطبيق سليماً.
    }
  }

  /// حفظ اسم المستخدم لتعبئة حقل الدخول في المرة القادمة — الكتابة والحالة في مكان واحد
  /// Persist the username for the next login prefill, keeping the write and the state in one place.
  ///
  /// يُعيد القيمة التي حُفظت فعلاً حتى يضعها المستدعي في الحالة بنفسه؛ و`null` تعني «لا شيء
  /// صالح للحفظ» فيُمسح المفتاح بدل الإبقاء على اسم قديم مضلِّل.
  /// Returns the value actually stored so the caller can put it in the state; `null` means there was
  /// nothing worth saving, in which case the key is cleared rather than left stale.
  Future<String?> _rememberUsername({
    required String? canonical,
    required String typed,
  }) async {
    final value = usernameToRemember(canonical: canonical, typed: typed);

    if (value == null) {
      await _storage.deleteLastUsername();
      return null;
    }

    await _storage.saveLastUsername(value);
    return value;
  }

  /// نسيان الاسم المحفوظ (زر المسح داخل حقل اسم المستخدم) — الجهاز المشترك يبدأ نظيفاً
  /// Forget the remembered username (the login field's clear button), so a shared device starts clean.
  Future<void> forgetLastUsername() async {
    await _storage.deleteLastUsername();
    state = state.copyWith(lastUsername: () => null);
  }

  /// تسجيل الخروج
  /// Log out: the session ends, and so does every cached grant with it.
  Future<void> logout() async {
    _lastUserActivityAt = null;
    _isRefreshingSession = false;
    state = state.copyWith(isLoading: true);
    await _repository.logout();
    await refreshBiometricStatus();
    // خرج المستخدم فلا يُنسب إليه أي مستند يُطبع بعدها على هذا الجهاز
    // The user is gone: no later document on this device may be credited to them.
    ReportPrintIdentity.clear();
    state = AuthState(
      selectedUserType: state.selectedUserType,
      biometricCapability: state.biometricCapability,
      isBiometricEnabled: state.isBiometricEnabled,
      // الاسم المحفوظ يُنقل مع الحالة الجديدة، وإلا لم يظهر إلا بعد إعادة تشغيل التطبيق
      // The remembered name travels with the fresh state; otherwise it only appears after a restart.
      lastUsername: state.lastUsername,
    );
  }

  /// تسجيل الخروج الإجباري (عند 401 أو انتهاء الموعد محلياً أو فشل التحقق من المنح)
  /// Forced logout: a 401, an expired local deadline, or a failed permission verification.
  ///
  /// يمسح التخزين بنفسه لأن مسار الحارس لا يمر بـ `ErrorInterceptor`: بلا ذلك يبقى التوكن على
  /// الجهاز ويُستعاد «مسجّل الدخول» عند أول إعادة تشغيل بعد الخروج. `clearAll()` تُبقي أثر البصمة
  /// ورابط الـ API كما في الخروج العادي، فلا يفقد المستخدم دخوله بالبصمة بسبب انتهاء الخمول.
  /// It wipes storage itself because the watchdog path never touches ErrorInterceptor: otherwise the
  /// token survives on the device and the next app start reads back as "signed in". clearAll keeps
  /// the biometric enrollment and the API URL, exactly as a normal logout does, so an idle timeout
  /// never costs the user their fingerprint sign-in.
  bool _isSilentBiometricInProgress = false;

  /// معالجة 401 من الخادم: محاولة إعادة مصادقة صامتة بالبصمة أولاً إن كانت مفعلة، وإلا نافذة إعادة الدخول
  void handleUnauthorized() {
    // أثناء تنفيذ تسجيل دخول (نافذة إعادة المصادقة أو شاشة الدخول) لا يُفتح حوار جديد:
    // الطلب المتأخر لردّه 401 يجب أن ينتظر نتيجة الدخول الجارية.
    // While a sign-in is in flight (re-auth dialog or login screen) never open another dialog:
    // a late 401 must wait for the sign-in already underway.
    if (state.isLoading || state.isBiometricLoading) return;
    if (_isCheckingRestoredSession) {
      forceLogout(
        reason: AppException.sessionExpiredMessage,
        explicit: true,
      );
      return;
    }
    if (state.isAuthenticated) {
      if (state.isBiometricEnabled &&
          state.user != null &&
          !state.requiresReauth &&
          !_isSilentBiometricInProgress) {
        unawaited(_trySilentBiometricReauth());
        return;
      }
      requestReauth(
        reason:
            'انتهت صلاحية الجلسة أو انقطع الاتصال، يرجى إعادة تسجيل الدخول للمتابعة دون فقدان بياناتك',
      );
      return;
    }
    forceLogout();
  }

  Future<void> _trySilentBiometricReauth() async {
    final user = state.user;
    if (user == null || _isSilentBiometricInProgress) return;
    _isSilentBiometricInProgress = true;
    try {
      final authenticated = await _biometricService.authenticate(
        reason: 'تأكيد الهوية بالبصمة لاستئناف الجلسة',
      );
      if (!authenticated) {
        requestReauth(
          reason:
              'انتهت صلاحية الجلسة، يرجى إعادة تسجيل الدخول للمتابعة دون فقدان بياناتك',
        );
        return;
      }
      final deviceToken = await DeviceIdHelper.getDeviceToken(
        storage: _storage,
      );
      final result = await _repository.biometricLogin(
        userId: user.id,
        deviceToken: deviceToken,
        userType: state.selectedUserType,
      );
      if (result.success && result.user != null) {
        final snapshot = await _repository.restorePermissions();
        ReportPrintIdentity.set(result.user!.displayName);
        state = state
            .copyWith(
              isAuthenticated: true,
              user: result.user,
              requiresReauth: false,
              reauthReason: () => null,
              errorMessage: null,
            )
            .withPermissions(snapshot);
        return;
      }
      requestReauth(
        reason:
            'انتهت صلاحية الجلسة، يرجى إعادة تسجيل الدخول للمتابعة دون فقدان بياناتك',
      );
    } catch (_) {
      requestReauth(
        reason:
            'انتهت صلاحية الجلسة، يرجى إعادة تسجيل الدخول للمتابعة دون فقدان بياناتك',
      );
    } finally {
      _isSilentBiometricInProgress = false;
    }
  }

  /// طلب إعادة تسجيل الدخول في نافذة منبثقة مع الحفاظ على الشاشة الحالية والمدخلات
  void requestReauth({String? reason}) {
    if (!state.isAuthenticated ||
        state.requiresReauth ||
        state.isLoading ||
        state.isBiometricLoading) {
      return;
    }
    _isRefreshingSession = false;
    state = state.copyWith(
      requiresReauth: true,
      reauthReason:
          () =>
              reason ??
              'انتهت صلاحية الجلسة، يرجى إعادة تسجيل الدخول للمتابعة دون فقدان بياناتك',
      errorMessage: null,
    );
  }

  void forceLogout({
    String? reason,
    bool silent = false,
    bool explicit = false,
  }) {
    // حماية نافذة إعادة المصادقة من السباق: أثناء عرض النافذة لا يُسمح بأي طرد تلقائي
    // Protect the re-auth dialog from races: while it is active, automatic forceLogout is ignored.
    if (state.requiresReauth && !explicit) return;
    _lastUserActivityAt = null;
    _isRefreshingSession = false;
    unawaited(_storage.clearAll());
    // نفس قاعدة الخروج العادي: لا هوية طابع بلا جلسة سارية
    // Same rule as a normal logout: no printing identity without a live session.
    ReportPrintIdentity.clear();

    state = AuthState(
      selectedUserType: state.selectedUserType,
      biometricCapability: state.biometricCapability,
      isBiometricEnabled: state.isBiometricEnabled,
      // نفس السبب: الخروج الإجباري لا يطمس آخر اسم دخول ناجح
      // Same reason: a forced logout never erases the last successful username.
      lastUsername: state.lastUsername,
      // `reason` ظاهري بحت: القرار وأثره واحدان، والفرق فقط أن المستخدم يرى سبب الشاشة
      // `reason` is display-only: the decision and its effect are identical, the difference is that
      // the user is told why the login screen appeared.
      // `silent` يترك شاشة الدخول بلا أي تنبيه: يُستخدم حين لا يملك الجلسة أي منح أصلاً، فيُعاد
      // المستخدم إلى الدخول بهدوء بدل إظهار رسالة تحذير.
      // `silent` leaves the login screen with no message at all — used when a session simply holds
      // no grants, so the user is returned to sign-in quietly instead of being shown a warning.
      errorMessage:
          silent
              ? null
              : (reason ?? 'انتهت صلاحية الجلسة، يرجى تسجيل الدخول مجدداً'),
    );
  }

  /// لقطة أولية من حمولة المستخدم في استجابة الدخول
  /// Seed snapshot from the user payload of a sign-in response.
  ///
  /// استجابات `login` و`biometricLogin` تحمل المنح نفسها التي يحملها `GET /auth/permissions`
  /// (منذ المرحلة 2)، فلا تبرُر الواجهة بقسم قبل أن تصل اللقطة. موعد انتهاء الجلسة يبقى مجهولاً
  /// حتى التحديث الأول لأنّه يخصّ التوكن لا الحساب.
  /// Sign-in responses already embed the same grants as the permissions endpoint, so the UI is
  /// never naked before the first refresh. The session deadline stays unknown until that refresh,
  /// since it belongs to the token rather than the account.
  PermissionSnapshot _snapshotFrom(UserModel user) {
    return PermissionSnapshot(
      userId: user.id,
      isAdmin: user.isAdmin,
      permissions: user.permissions,
    );
  }
}

/// مزود حالة المصادقة الرئيسي
final authNotifierProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);
