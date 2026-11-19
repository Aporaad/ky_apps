import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ky_apps/core/widgets/app_exit_guard.dart';

/// اختبارات حارس الخروج: لا خروج بلا تأكيد، والتأكيد يخرج فعلًا
/// Exit-guard tests: no exit without confirmation, and confirmation really exits.
void main() {
  Future<void> pumpGuard(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: AppExitGuard(
          child: Scaffold(body: Center(child: Text('محتوى البوابة'))),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('system back asks first and cancel keeps the screen open', (
    tester,
  ) async {
    await pumpGuard(tester);

    // لا ننتظر `handlePopRoute` قبل الضغط: المراقب ينتظر جواب المستخدم، فالانتظار
    // قبل pump يُقفل الاختبار. نبدأ الطلب ثم نرسم ثم نتفاعل ثم ننتظر النتيجة.
    // Do not await `handlePopRoute` before tapping: the observer awaits the user's answer,
    // so awaiting before pumping deadlocks the test. Start it, pump, interact, then await.
    final handled = tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('الخروج من التطبيق'), findsOneWidget);
    expect(find.text('هل تريد الخروج من التطبيق؟'), findsOneWidget);
    expect(find.text('محتوى البوابة'), findsOneWidget);

    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();

    expect(await handled, isTrue);
    expect(find.text('الخروج من التطبيق'), findsNothing);
    expect(find.text('محتوى البوابة'), findsOneWidget);
  });

  testWidgets('back closes an open drawer before asking to exit', (
    tester,
  ) async {
    final scaffoldKey = GlobalKey<ScaffoldState>();
    await tester.pumpWidget(
      MaterialApp(
        home: AppExitGuard(
          // نفس ما تفعله بوابة الموظف: يغلق الدرج قبل أي حوار خروج
          // Exactly what the employee portal does: close the drawer before any exit dialog.
          onBackPressed: () async {
            if (scaffoldKey.currentState?.isDrawerOpen ?? false) {
              scaffoldKey.currentState!.closeDrawer();
              return true;
            }
            return false;
          },
          child: Scaffold(
            key: scaffoldKey,
            drawer: const Drawer(child: Text('عنصر القائمة')),
            body: const Center(child: Text('محتوى البوابة')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    scaffoldKey.currentState!.openDrawer();
    await tester.pumpAndSettle();
    expect(find.text('عنصر القائمة'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    // الرجوع يغلق القائمة أولًا، ولا يسأل عن الخروج وهي مفتوحة
    // Back closes the drawer first; it must not ask about exit while it is open.
    expect(scaffoldKey.currentState!.isDrawerOpen, isFalse);
    expect(find.text('الخروج من التطبيق'), findsNothing);
  });

  testWidgets('confirming the dialog sends the system exit call', (
    tester,
  ) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call);

        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await pumpGuard(tester);
    final handled = tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.text('خروج'));
    await tester.pumpAndSettle();

    expect(await handled, isTrue);
    expect(calls.map((call) => call.method), contains('SystemNavigator.pop'));
  });

  testWidgets('a desktop exit request is cancelled until confirmed', (
    tester,
  ) async {
    await pumpGuard(tester);

    final response = tester.binding.handleRequestAppExit();
    await tester.pumpAndSettle();

    expect(find.text('الخروج من التطبيق'), findsOneWidget);

    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();

    expect(await response, AppExitResponse.cancel);
  });

  testWidgets('a desktop exit request exits after confirmation', (
    tester,
  ) async {
    await pumpGuard(tester);

    final response = tester.binding.handleRequestAppExit();
    await tester.pumpAndSettle();

    await tester.tap(find.text('خروج'));
    await tester.pumpAndSettle();

    expect(await response, AppExitResponse.exit);
  });

  group('inside the real GoRouter', () {
    late GoRouter router;

    Future<void> pumpRouter(WidgetTester tester) async {
      final scaffoldKey = GlobalKey<ScaffoldState>();
      router = GoRouter(
        initialLocation: '/home',
        routes: [
          GoRoute(
            path: '/home',
            builder:
                (context, state) => AppExitGuard(
                  onBackPressed: () async {
                    if (scaffoldKey.currentState?.isDrawerOpen ?? false) {
                      scaffoldKey.currentState!.closeDrawer();
                      return true;
                    }
                    return false;
                  },
                  child: Scaffold(
                    key: scaffoldKey,
                    drawer: Drawer(child: Text('درج البوابة')),
                    body: Column(
                      children: [
                        Text('الرئيسية'),
                        _OpenDrawerButton(),
                        _PushDetailsButton(),
                      ],
                    ),
                  ),
                ),
          ),
          GoRoute(
            path: '/details',
            builder:
                (context, state) => const Scaffold(body: Text('شاشة مدفوعة')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
    }

    testWidgets('back at the root asks before exiting', (tester) async {
      await pumpRouter(tester);

      final handled = tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('الخروج من التطبيق'), findsOneWidget);

      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();

      expect(await handled, isTrue);
      expect(find.text('الرئيسية'), findsOneWidget);
    });

    testWidgets('a pushed route pops normally without asking', (tester) async {
      await pumpRouter(tester);

      await tester.tap(find.text('فتح التفاصيل'));
      await tester.pumpAndSettle();
      expect(find.text('شاشة مدفوعة'), findsOneWidget);

      final handled = tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(await handled, isTrue);
      expect(find.text('شاشة مدفوعة'), findsNothing);
      expect(find.text('الرئيسية'), findsOneWidget);
      expect(find.text('الخروج من التطبيق'), findsNothing);
    });

    testWidgets('the drawer closes before the guard asks', (tester) async {
      await pumpRouter(tester);

      await tester.tap(find.text('فتح الدرج'));
      await tester.pumpAndSettle();
      expect(
        tester.state<ScaffoldState>(find.byType(Scaffold)).isDrawerOpen,
        isTrue,
      );

      final handled = tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(await handled, isTrue);
      // الدرج يُغلق قبل أن يصل الطلب إلى الحارس — لا حوار خروج وهو مفتوح
      // The drawer closes before the request reaches the guard — no exit dialog while open.
      expect(
        tester.state<ScaffoldState>(find.byType(Scaffold)).isDrawerOpen,
        isFalse,
      );
      expect(find.text('الخروج من التطبيق'), findsNothing);
    });
  });
}

/// زر يدفع مسارًا فرعيًا عبر GoRouter — كما تفعل شاشات المشروع
/// A button that pushes a child route through GoRouter — as the project's screens do.
class _PushDetailsButton extends StatelessWidget {
  const _PushDetailsButton();

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () => context.push('/details'),
      child: const Text('فتح التفاصيل'),
    );
  }
}

/// زر يفتح درج الـ Scaffold — يماثل أيقونة القائمة في بوابة الموظف
/// A button that opens the Scaffold drawer — mirrors the menu icon in the employee portal.
class _OpenDrawerButton extends StatelessWidget {
  const _OpenDrawerButton();

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder:
          (innerContext) => TextButton(
            onPressed: () => Scaffold.of(innerContext).openDrawer(),
            child: const Text('فتح الدرج'),
          ),
    );
  }
}
