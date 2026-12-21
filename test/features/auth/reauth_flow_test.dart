import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/features/auth/data/models/user_model.dart';
import 'package:ky_apps/features/auth/presentation/providers/auth_notifier.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
  });
  group('Reauth flow (preserving data-entry screens on session interruption)', () {
    test('AuthState defaults requiresReauth to false', () {
      const state = AuthState();
      expect(state.requiresReauth, isFalse);
      expect(state.reauthReason, isNull);
    });

    test('requestReauth sets requiresReauth=true while keeping isAuthenticated=true and user', () async {
      final user = UserModel(
        id: 1,
        username: 'ahmed',
        nameAr: 'أحمد',
        userType: 1,
        permissions: const ['customers.view'],
      );

      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(authNotifierProvider.notifier);
      await notifier.checkAuthStatus();
      // Seed an authenticated state
      notifier.state = AuthState(
        isAuthenticated: true,
        user: user,
        permissions: const {'customers.view'},
      );

      notifier.handleUnauthorized();

      final updated = container.read(authNotifierProvider);
      expect(updated.isAuthenticated, isTrue);
      expect(updated.requiresReauth, isTrue);
      expect(updated.user?.username, 'ahmed');
      expect(updated.reauthReason, isNotNull);
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });

    test('handleUnauthorized falls back to forceLogout when not authenticated', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(authNotifierProvider.notifier);
      await notifier.checkAuthStatus();
      expect(container.read(authNotifierProvider).isAuthenticated, isFalse);

      notifier.handleUnauthorized();

      final updated = container.read(authNotifierProvider);
      expect(updated.isAuthenticated, isFalse);
      expect(updated.requiresReauth, isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });

    test(
      'explicit logout clears a restored expired session during reauth state',
      () async {
        final user = UserModel(
          id: 1,
          username: 'ahmed',
          nameAr: 'أحمد',
          userType: 1,
          permissions: const ['customers.view'],
        );
        final container = ProviderContainer();
        addTearDown(container.dispose);

        final notifier = container.read(authNotifierProvider.notifier);
        await notifier.checkAuthStatus();
        notifier.state = AuthState(isAuthenticated: true, user: user);
        notifier.requestReauth(reason: 'انتهت الجلسة');

        notifier.forceLogout(reason: 'انتهت الجلسة', explicit: true);

        final updated = container.read(authNotifierProvider);
        expect(updated.isAuthenticated, isFalse);
        expect(updated.requiresReauth, isFalse);
        expect(updated.errorMessage, 'انتهت الجلسة');
      },
    );
  });
}
