import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/features/auth/data/models/permission_snapshot_model.dart';
import 'package:ky_apps/features/auth/data/models/user_model.dart';
import 'package:ky_apps/features/auth/presentation/providers/auth_notifier.dart';
import 'package:ky_apps/features/home/data/models/home_layout.dart';
import 'package:ky_apps/features/home/domain/home_card_size.dart';
import 'package:ky_apps/features/home/presentation/providers/home_layout_notifier.dart';
import 'package:ky_apps/features/home/presentation/screens/home_customize_screen.dart';
import 'package:ky_apps/features/home/presentation/screens/home_dashboard_screen.dart';
import 'package:ky_apps/features/employee_portal/presentation/widgets/portal_section_scope.dart';

class _StubAuth extends AuthNotifier {
  @override
  AuthState build() => AuthState(
    isAuthenticated: true,
    user: const UserModel(
      id: 7,
      username: 'arslan',
      nameAr: 'أرسلان',
      branchNo: 1,
      isAdmin: true,
    ),
  ).withPermissions(const PermissionSnapshot(userId: 7, isAdmin: true));
}

class _StubLayout extends HomeLayoutNotifier {
  _StubLayout(this._state);

  final HomeLayoutState _state;

  @override
  HomeLayoutState build() => _state;
}

Future<void> _pumpCustomize(
  WidgetTester tester,
  double width,
  HomeCardSize size, {
  double scale = 1.0,
  int? tapTab,
}) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authNotifierProvider.overrideWith(_StubAuth.new),
        homeLayoutNotifierProvider.overrideWith(
          () => _StubLayout(
            HomeLayoutState(layout: HomeLayout(userId: 7, size: size)),
          ),
        ),
      ],
      child: MaterialApp(
        builder:
            (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
        home: const HomeCustomizeScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();

  if (tapTab != null) {
    final label = <String>['المفعّلة', 'المتاحة', 'العرض'][tapTab];
    await tester.tap(find.textContaining(label).first);
    await tester.pumpAndSettle();
  }
}

Future<void> _pumpHome(
  WidgetTester tester,
  double width,
  HomeCardSize size, {
  double scale = 1.0,
}) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authNotifierProvider.overrideWith(_StubAuth.new),
        homeLayoutNotifierProvider.overrideWith(
          () => _StubLayout(
            HomeLayoutState(layout: HomeLayout(userId: 7, size: size)),
          ),
        ),
      ],
      child: MaterialApp(
        builder:
            (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
        home: Scaffold(
          body: PortalSectionScope(
            openSection: (_) {},
            child: HomeDashboardScreen(now: DateTime(2026, 11, 18)),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final width in <double>[320, 360, 390, 411, 600, 768, 1024]) {
    for (final scale in <double>[1.0, 1.25]) {
      for (final size in HomeCardSize.values) {
        testWidgets(
          'customize w=$width scale=$scale size=${size.name}',
          (tester) async {
            await _pumpCustomize(tester, width, size, scale: scale, tapTab: 2);
            final error = tester.takeException();
            if (error != null) {
              // ignore: avoid_print
              print(
                'CUSTOMIZE FAIL w=$width scale=$scale size=${size.name} -> $error',
              );
            }
            expect(error, isNull);
          },
        );

        testWidgets(
          'home w=$width scale=$scale size=${size.name}',
          (tester) async {
            await _pumpHome(tester, width, size, scale: scale);
            final error = tester.takeException();
            if (error != null) {
              // ignore: avoid_print
              print(
                'HOME FAIL w=$width scale=$scale size=${size.name} -> $error',
              );
            }
            expect(error, isNull);
          },
        );
      }
    }
  }
}
