import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/constants/permission_codes.dart';
import 'package:ky_apps/features/auth/presentation/providers/auth_notifier.dart';
import 'package:ky_apps/features/tailoring_line/data/models/tailor_models.dart';
import 'package:ky_apps/features/tailoring_line/presentation/providers/tailor_line_providers.dart';
import 'package:ky_apps/features/tailoring_line/presentation/widgets/tailor_sections_picker_dialog.dart';

class _Harness extends StatelessWidget {
  final void Function(TailorSectionPickerResult?)? onPicked;

  const _Harness({this.onPicked});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () async {
            final result = await showTailorSectionPicker(context);
            onPicked?.call(result);
          },
          child: const Text('فتح'),
        ),
      ),
    );
  }
}

class _FakeAuthNotifier extends AuthNotifier {
  final AuthState fakeState;

  _FakeAuthNotifier(this.fakeState);

  @override
  AuthState build() => fakeState;
}

Widget _app({
  required AuthState auth,
  TailorSummary summary = const TailorSummary(),
  void Function(TailorSectionPickerResult?)? onPicked,
}) {
  return ProviderScope(
    overrides: [
      authNotifierProvider.overrideWith(() => _FakeAuthNotifier(auth)),
      tailorSummaryProvider.overrideWith((ref) async => summary),
    ],
    child: MaterialApp(home: _Harness(onPicked: onPicked)),
  );
}

void main() {
  testWidgets('renders only the granted tailor stations with counters', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _app(
        auth: const AuthState(
          isAuthenticated: true,
          permissions: {Perm.prodToTailorView},
        ),
        summary: const TailorSummary(
          sections: {
            'to_tailor': TailorCount(pieces: 12, invoices: 4),
          },
        ),
      ),
    );

    await tester.tap(find.text('فتح'));
    await tester.pumpAndSettle();

    expect(find.text('التسليم إلى الخياط'), findsOneWidget);
    expect(find.text('استلام من الخياط'), findsNothing);
    expect(find.text('التحويل بين الخياطين'), findsNothing);
    expect(find.text('12 قطعة · 4 فاتورة'), findsOneWidget);
  });

  testWidgets('an admin sees all three tailor stations', (tester) async {
    await tester.pumpWidget(
      _app(auth: const AuthState(isAuthenticated: true, isAdmin: true)),
    );

    await tester.tap(find.text('فتح'));
    await tester.pumpAndSettle();

    expect(find.text('التسليم إلى الخياط'), findsOneWidget);
    expect(find.text('استلام من الخياط'), findsOneWidget);
    expect(find.text('التحويل بين الخياطين'), findsOneWidget);
  });

  testWidgets('a user without any tailor grant sees the lock state', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(auth: const AuthState(isAuthenticated: true)),
    );

    await tester.tap(find.text('فتح'));
    await tester.pumpAndSettle();

    expect(
      find.text('لا تملك صلاحية على أي قسم في خط الخياطين'),
      findsOneWidget,
    );
  });
}
