import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/constants/permission_codes.dart';
import 'package:ky_apps/features/auth/presentation/providers/auth_notifier.dart';
import 'package:ky_apps/features/production_line/data/models/production_models.dart';
import 'package:ky_apps/features/production_line/domain/production_sections.dart';
import 'package:ky_apps/features/production_line/presentation/providers/production_line_providers.dart';
import 'package:ky_apps/features/production_line/presentation/widgets/section_picker_dialog.dart';

/// أداة اختبار النافذة: زر يفتحها ويحفظ القسم العائد
/// The picker harness: a button that opens it and captures the returned station.
class _Harness extends StatelessWidget {
  final void Function(ProductionSection?)? onPicked;

  const _Harness({this.onPicked});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () async {
            final section = await showProductionSectionPicker(context);
            onPicked?.call(section);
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
  ProductionSummary summary = const ProductionSummary(),
  void Function(ProductionSection?)? onPicked,
}) {
  return ProviderScope(
    overrides: [
      authNotifierProvider.overrideWith(() => _FakeAuthNotifier(auth)),
      productionSummaryProvider.overrideWith((ref) async => summary),
    ],
    child: MaterialApp(home: _Harness(onPicked: onPicked)),
  );
}

void main() {
  testWidgets('renders only the granted stations, centered', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _app(
        auth: const AuthState(
          isAuthenticated: true,
          permissions: {Perm.prodApprovalView, Perm.prodToCutView},
        ),
        summary: const ProductionSummary(
          sections: {
            'approval': ProductionCount(pieces: 6, invoices: 6),
            'to_cut': ProductionCount(pieces: 513, invoices: 95),
          },
        ),
      ),
    );

    await tester.tap(find.text('فتح'));
    await tester.pumpAndSettle();

    expect(find.text('اعتماد الطلبات'), findsOneWidget);
    expect(find.text('التسليم إلى القص'), findsOneWidget);
    expect(find.text('استلام من القص'), findsNothing);
    expect(find.text('6 قطعة · 6 فاتورة'), findsOneWidget);

    final dialog = tester.getRect(find.byType(Dialog));
    expect((dialog.center.dx - 640).abs(), lessThan(2));
  });

  testWidgets('an admin sees eight stations, five of them soon', (tester) async {
    await tester.pumpWidget(
      _app(
        auth: const AuthState(isAuthenticated: true, isAdmin: true),
      ),
    );

    await tester.tap(find.text('فتح'));
    await tester.pumpAndSettle();

    expect(find.text('اعتماد الطلبات'), findsOneWidget);
    expect(find.text('التجهيز النهائي'), findsOneWidget);
    expect(find.byType(ProductionSoonChip), findsNWidgets(5));
  });

  testWidgets('tapping a station returns it to the caller', (tester) async {
    ProductionSection? picked;

    await tester.pumpWidget(
      _app(
        auth: const AuthState(
          isAuthenticated: true,
          permissions: {Perm.prodApprovalView},
        ),
        onPicked: (section) => picked = section,
      ),
    );

    await tester.tap(find.text('فتح'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('اعتماد الطلبات'));
    await tester.pumpAndSettle();

    expect(picked?.id, 'approval');
  });

  testWidgets('a user without any production grant sees the lock state', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(auth: const AuthState(isAuthenticated: true)),
    );

    await tester.tap(find.text('فتح'));
    await tester.pumpAndSettle();

    expect(
      find.text('لا تملك صلاحية على أي قسم في خط الإنتاج'),
      findsOneWidget,
    );
  });
}
