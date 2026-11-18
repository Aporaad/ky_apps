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

void main() {
  testWidgets('customize narrow', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authNotifierProvider.overrideWith(_StubAuth.new),
          homeLayoutNotifierProvider.overrideWith(
            () => _StubLayout(
              HomeLayoutState(
                layout: HomeLayout(
                  userId: 7,
                  size: HomeCardSize.medium,
                ),
              ),
            ),
          ),
        ],
        child: MaterialApp(
          builder:
              (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(1.25)),
                child: child!,
              ),
          home: const HomeCustomizeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('العرض').first);
    await tester.pumpAndSettle();
  });
}
