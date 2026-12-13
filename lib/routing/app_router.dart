import 'package:go_router/go_router.dart';
import 'package:flutter/widgets.dart';
import '../core/widgets/app_exit_guard.dart';
import '../features/auth/presentation/screens/splash_screen.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/employee_portal/presentation/screens/employee_main_layout.dart';
import '../features/settings/presentation/screens/api_settings_screen.dart';
import '../features/settings/presentation/screens/security_settings_screen.dart';

/// موجه التطبيق المركزي (GoRouter)
/// Centralized App Router with protected navigation
final rootNavigatorKey = GlobalKey<NavigatorState>();

final appRouter = GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: '/splash',
  routes: [
    GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),
    GoRoute(
      path: '/login',
      builder: (context, state) => const AppExitGuard(child: LoginScreen()),
    ),
    GoRoute(
      path: '/employee',
      // بوابة الموظف تحمل حارسها بنفسها: الحارس يحتاج ScaffoldState لإغلاق
      // القائمة الجانبية قبل السؤال، ولا يملك ذلك من خارج الشجرة.
      // The portal carries its own guard: the guard needs ScaffoldState to close the
      // side drawer before asking, which it cannot reach from outside the tree.
      builder: (context, state) => const EmployeeMainLayout(),
    ),
    // إعدادات الـ API فقط (تُفتح من شاشة تسجيل الدخول وقسم الإعدادات)
    GoRoute(
      path: '/api-settings',
      builder: (context, state) => const ApiSettingsScreen(),
    ),
    // إعدادات الأمان: البصمة وكلمة المرور (تُفتح من قسم الإعدادات فقط)
    GoRoute(
      path: '/security-settings',
      builder: (context, state) => const SecuritySettingsScreen(),
    ),
  ],
);
