import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/notifications/notification_bootstrap.dart';
import 'core/state/session_view_state.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/restart_widget.dart';
import 'features/app_config/presentation/providers/app_config_notifier.dart';
import 'features/auth/presentation/providers/auth_notifier.dart';
import 'features/auth/presentation/widgets/reauth_dialog.dart';
import 'features/notifications/presentation/widgets/notification_bell_button.dart';
import 'routing/app_router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationBootstrap.initialize();
  // نهيّئ لوحة الألوان من الكاش قبل أول بناء للسمة حتى يظهر الشكل الصحيح من البداية
  // Seed the palette from cache before the first theme build, so the correct look shows
  // from the very first frame (before the server sync completes).
  await bootstrapAppConfig();
  // يجب أن يكون RestartWidget خارج ProviderScope حتى يؤدي تبديل الـ API إلى التخلص من
  // كل providers والكاشات الموجودة في الذاكرة، وليس إعادة بناء KyApp فقط.
  // RestartWidget must wrap ProviderScope so an API switch disposes every provider and its
  // in-memory cache instead of rebuilding KyApp while stale state remains alive.
  runApp(const RestartWidget(child: ProviderScope(child: KyApp())));
  WidgetsBinding.instance.addPostFrameCallback((_) {
    NotificationBootstrap.dispatchPendingTap();
  });
}

/// التطبيق الرئيسي مع دعم التعريب الكامل واتجاه RTL
/// Main Application with full Arabic localization and RTL support
/// أصبح `ConsumerWidget` يراقب تهيئة التطبيق فيُعيد بناء السمة والعنوان فور تغيّرهما.
/// Now a [ConsumerWidget] that watches the app config, rebuilding the theme and title live.
bool _isReauthDialogOpen = false;

class KyApp extends ConsumerWidget {
  const KyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    NotificationBootstrap.onNotificationTap = (_) {
      final authState = ref.read(authNotifierProvider);
      // إذا كان فحص الجلسة الأولي قيد التنفيذ، نؤجّل فتح الإشعار حتى تكتمل النتيجة
      if (authState.isLoading) return false;
      if (!authState.isAuthenticated) {
        appRouter.go('/login');
        return true;
      }
      final navigator = rootNavigatorKey.currentState;
      if (navigator == null) return false;
      showDialog<void>(
        context: navigator.context,
        barrierDismissible: true,
        builder: (_) => const NotificationCenterDialog(),
      );
      return true;
    };

    ref.listen(authNotifierProvider.select((s) => s.isLoading), (
      previous,
      next,
    ) {
      if (previous == true && !next) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          NotificationBootstrap.dispatchPendingTap();
        });
      }
    });

    // نراقب التهيئة: أي حفظ جديد يعيد بناء ThemeData من `AppPalette` المحدَّث
    // Watch the config: any save rebuilds ThemeData from the updated AppPalette.
    final appName = ref.watch(
      appConfigNotifierProvider.select((s) => s.config.appName),
    );
    // أي سقوط من «مُصادق» إلى «غير مُصادق» يذهب لشاشة الدخول، من أي مسار جاء
    // Any fall from signed-in to signed-out routes to the login screen, wherever it came from.
    //
    // centralized هنا لأن مخرجات الجلسة ثلاث: إنهاء المدير للجلسة (401 من أول طلب)، ومهلة الخمول
    // (حارس محلي بلا طلب أصلاً)، وتسجيل الخروج العادي. ترك التوجيه لكل شاشة يعني مساراً ناقصاً
    // دائماً — وهو سبب بقاء الشاشات مرسومة بعد انتهاء الجلسة.
    // It lives here because the session ends three ways: an admin terminating it (a 401 on the next
    // request), an idle timeout (a local check with no request at all), and a normal logout. Letting
    // each screen navigate is how one of them always ends up missing — and why dead sessions kept
    // drawing the portal.
    ref.listen(authNotifierProvider.select((s) => s.isAuthenticated), (
      previous,
      next,
    ) {
      if (previous == true && !next) {
        // تفريغ حالة البحث/الفلاتر لكل الأقسام قبل الانتقال إلى /login —
        // ثلاث مخارج للجلسة (إنهاء المدير، مهلة الخمول، الخروج العادي)
        // تسقط كلُّها من «مُصادق» إلى لا مُصادق، فمسارٌ واحدٌ للتنظيف
        // يعني أنه لا مخرجٍ يُنسى. `reload: false` داخل الدالة: لن يعود
        // المستخدم إلى أي قسم، فإعادة جلب قائمةٍ لن تُرى هدرٌ للشبكة.
        // Wipe every section's transient search/filter state before routing
        // away. All three session endings (admin termination, idle timeout,
        // normal logout) fall from signed-in to signed-out, and one cleanup
        // path means none is ever missed — the same lesson as routing.
        // The helper passes `reload: false`: no section is coming back into
        // view, so refetching would only burn bandwidth.
        resetSessionViewState(ref);
        appRouter.go('/login');
      }
    });

    ref.listen(authNotifierProvider.select((s) => s.requiresReauth), (
      previous,
      next,
    ) {
      if (previous != true && next) {
        _openReauthDialogIfPossible(ref);
      } else if (previous == true && !next && _isReauthDialogOpen) {
        _isReauthDialogOpen = false;
        final navigator = rootNavigatorKey.currentState;
        if (navigator != null && navigator.canPop()) {
          navigator.pop();
        }
      }
    });

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown:
          (_) => ref.read(authNotifierProvider.notifier).recordUserActivity(),
      child: MaterialApp.router(
        title: appName,
        debugShowCheckedModeBanner: false,
        // السمة تُبنى من اللوحة الزمنية لتعكس الألوان/الخط الحاليين
        // The theme is built from the runtime palette to reflect current colors/font.
        theme: AppTheme.build(),
        routerConfig: appRouter,
        // التعريب ودعم اتجاه الواجهة من اليمين إلى اليسار (RTL)
        locale: const Locale('ar', 'SA'),
        supportedLocales: const [Locale('ar', 'SA'), Locale('en', 'US')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) {
          final mediaQuery = MediaQuery.of(context);
          // ضبط سقف آمن لتكبير الخطوط لتفادي مشاكل Overflow في الشاشات الصغيرة
          final clampedTextScaler = mediaQuery.textScaler.clamp(
            minScaleFactor: 0.85,
            maxScaleFactor: 1.25,
          );
          return MediaQuery(
            data: mediaQuery.copyWith(textScaler: clampedTextScaler),
            child: child ?? const SizedBox.shrink(),
          );
        },
      ),
    );
  }
}

void _openReauthDialogIfPossible(WidgetRef ref) {
  if (_isReauthDialogOpen) return;
  final navigator = rootNavigatorKey.currentState;
  if (navigator != null) {
    _showReauthDialog(navigator);
    return;
  }
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_isReauthDialogOpen) return;
    final authState = ref.read(authNotifierProvider);
    if (!authState.isAuthenticated || !authState.requiresReauth) return;
    final deferredNavigator = rootNavigatorKey.currentState;
    if (deferredNavigator != null) {
      _showReauthDialog(deferredNavigator);
    } else {
      ref
          .read(authNotifierProvider.notifier)
          .forceLogout(reason: 'انتهت صلاحية الجلسة، يرجى تسجيل الدخول مجدداً');
    }
  });
}

void _showReauthDialog(NavigatorState navigator) {
  _isReauthDialogOpen = true;
  showDialog<void>(
    context: navigator.context,
    barrierDismissible: false,
    builder: (_) => const ReauthDialog(),
  ).whenComplete(() {
    _isReauthDialogOpen = false;
  });
}
