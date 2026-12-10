import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ky_apps/features/tailoring/presentation/screens/multi_invoice_host_screen.dart';

/// اختبارات مضيف الإنشاء المتعدد: فتح نوافذ متعددة، عزل الحالة، تفرد المعرفات،
/// سقف النوافذ، تأكيد الإغلاق للنوافذ غير المحفوظة، واختبار الانحدار للفيضان.
/// Multi-window host tests: multiple windows, state isolation, unique session ids,
/// the window cap, the unsaved-close confirmation, and the overflow regression.
///
/// النوافذ هنا وهمية بلا شبكة — المضيف يقبل باني نافذة بديل خصيصاً للاختبار.
/// The windows here are stubs with no network — the host accepts a replacement
/// window builder exactly for tests.
void main() {
  Widget stubWindowBuilder(
    InvoiceSession session,
    VoidCallback onFinished,
    ValueChanged<bool> onDirty,
    ValueChanged<String> onCustomerNamed,
    bool Function() onSaveRequested,
    VoidCallback onSaveFinished,
  ) {
    return _StubWindow(
      sessionId: session.id,
      onFinished: onFinished,
      onDirty: onDirty,
      onCustomerNamed: onCustomerNamed,
      onSaveRequested: onSaveRequested,
      onSaveFinished: onSaveFinished,
    );
  }

  Future<void> pumpHost(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder:
              (context) => TextButton(
                onPressed:
                    () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder:
                            (_) => MultiInvoiceHostScreen(
                              windowBuilder: stubWindowBuilder,
                            ),
                      ),
                    ),
                child: const Text('open-host'),
              ),
        ),
      ),
    );
    await tester.tap(find.text('open-host'));
    await tester.pumpAndSettle();
  }

  group('MultiInvoiceHostScreen', () {
    testWidgets('يفتح نافذة أولى ويضيف نوافذ بمعرّفات فريدة', (tester) async {
      await pumpHost(tester);

      expect(find.byKey(const Key('field-w1')), findsOneWidget);

      await tester.tap(find.byKey(const Key('rail-add')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('field-w1')), findsOneWidget);
      expect(find.byKey(const Key('field-w2')), findsOneWidget);
    });

    testWidgets('زر التبديل بمنتصف الحد والإضافة بعد القائمة التي تتمدد حول الوسط', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await pumpHost(tester);

      await tester.tap(find.byKey(const Key('rail-toggle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('rail-add')));
      await tester.pumpAndSettle();

      final railLeft =
          tester.getTopLeft(find.byKey(const Key('multi-invoice-rail'))).dx;
      final toggleCenter = tester.getCenter(find.byKey(const Key('rail-toggle')));
      expect(toggleCenter.dx, closeTo(railLeft, 1));

      final firstTop = tester.getTopLeft(find.byKey(const Key('rail-tab-w1'))).dy;
      final secondTop = tester.getTopLeft(find.byKey(const Key('rail-tab-w2'))).dy;
      final addTop = tester.getTopLeft(find.byKey(const Key('rail-add'))).dy;
      final addBottom = tester.getBottomRight(find.byKey(const Key('rail-add'))).dy;
      expect(firstTop, lessThan(secondTop));
      expect(secondTop, lessThan(addTop));
      expect((firstTop + addBottom) / 2, closeTo(400, 28));

      await tester.tap(find.byKey(const Key('rail-add')));
      await tester.pumpAndSettle();
      final expandedFirstTop =
          tester.getTopLeft(find.byKey(const Key('rail-tab-w1'))).dy;
      final expandedAddBottom =
          tester.getBottomRight(find.byKey(const Key('rail-add'))).dy;
      expect(expandedFirstTop, lessThan(firstTop));
      expect(expandedAddBottom, greaterThan(addBottom));
    });

    testWidgets('عزل الحالة: نص نافذة يبقى محفوظاً بعد التنقل ذهاباً وعودة', (
      tester,
    ) async {
      await pumpHost(tester);
      await tester.tap(find.byKey(const Key('rail-add')));
      await tester.pumpAndSettle();

      // النافذة الجديدة هي النشطة — نكتب فيها ثم نغادرها ثم نعود إليها.
      // The new window is active — type into it, leave it, then come back.
      await tester.enterText(find.byKey(const Key('field-w2')), 'سلام');
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('rail-tab-w1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('field-w1')), findsOneWidget);

      await tester.tap(find.byKey(const Key('rail-tab-w2')));
      await tester.pumpAndSettle();
      expect(find.text('سلام'), findsOneWidget);
    });

    testWidgets('حفظ وإنهاء النافذة الأولى لا يمحو بيانات النافذة الثانية', (
      tester,
    ) async {
      await pumpHost(tester);
      await tester.tap(find.byKey(const Key('rail-add')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('field-w2')),
        'بيانات النافذة الثانية',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('rail-tab-w1')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('field-w1')),
        'بيانات النافذة الأولى',
      );
      await tester.tap(find.byKey(const Key('request-save-w1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('finish-w1')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('field-w1')), findsNothing);
      expect(find.byKey(const Key('field-w2')), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('field-w2')))
            .controller!
            .text,
        'بيانات النافذة الثانية',
      );
    });

    testWidgets('سقف النوافذ: خمسة فقط ويُرفض السادس برسالة', (tester) async {
      await pumpHost(tester);

      for (var i = 0; i < 4; i++) {
        await tester.tap(find.byKey(const Key('rail-add')));
        await tester.pumpAndSettle();
      }
      expect(find.byKey(const Key('field-w5')), findsOneWidget);

      await tester.tap(find.byKey(const Key('rail-add')));
      await tester.pumpAndSettle();

      expect(find.textContaining('أقصى عدد للنوافذ'), findsOneWidget);
      expect(find.byKey(const Key('field-w6')), findsNothing);
    });

    testWidgets('إغلاق نافذة غير محفوظة يطلب تأكيداً والإلغاء يُبقيها', (
      tester,
    ) async {
      await pumpHost(tester);
      await tester.tap(find.byKey(const Key('rail-add')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('dirty-w2')));
      await tester.pumpAndSettle();

      // زر الإغلاق في الشريط المطوي غير موجود — نفتح الشريط أولاً.
      // The close chip only exists in the open rail — open it first.
      await tester.tap(find.byKey(const Key('rail-toggle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('rail-close-w2')));
      await tester.pumpAndSettle();

      expect(find.text('إغلاق النافذة؟'), findsOneWidget);

      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('field-w2')), findsOneWidget);

      await tester.tap(find.byKey(const Key('rail-close-w2')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('إغلاق'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('field-w2')), findsNothing);
      expect(find.byKey(const Key('field-w1')), findsOneWidget);
    });

    testWidgets('إنهاء آخر نافذة يخرج من المضيف إلى الشاشة السابقة', (
      tester,
    ) async {
      await pumpHost(tester);

      await tester.tap(find.byKey(const Key('finish-w1')));
      await tester.pumpAndSettle();

      expect(find.text('open-host'), findsOneWidget);
      expect(find.byKey(const Key('rail-toggle')), findsNothing);
    });

    testWidgets('علامة التعديلات تظهر في الشريط — نقطة النافذة غير المحفوظة', (
      tester,
    ) async {
      await pumpHost(tester);

      // لا نقطة قبل أي تعديل — النافذة نظيفة.
      // No dot before any change — the window is clean.
      expect(find.byKey(const Key('dirty-dot-w1')), findsNothing);

      await tester.tap(find.byKey(const Key('dirty-w1')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('dirty-dot-w1')), findsOneWidget);
    });

    testWidgets('قفل الحفظ يمنع بدء حفظ نافذة ثانية حتى يكتمل الأول', (
      tester,
    ) async {
      await pumpHost(tester);
      await tester.tap(find.byKey(const Key('hold-save-w1')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('rail-add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('request-save-w2')));
      await tester.pumpAndSettle();

      expect(find.textContaining('بانتظار اكتمال حفظ'), findsOneWidget);

      await tester.tap(find.byKey(const Key('rail-tab-w1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('release-save-w1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('rail-tab-w2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('request-save-w2')));
      await tester.pumpAndSettle();

      expect(find.textContaining('بانتظار اكتمال حفظ'), findsNothing);
    });

    testWidgets('لا فيضان في التخطيط بحجمي الموبايل والحاسوب', (tester) async {
      final original = tester.view.physicalSize;
      final originalRatio = tester.view.devicePixelRatio;

      for (final size in const [Size(720, 1280), Size(2560, 1600)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 2.0;
        await pumpHost(tester);
        await tester.tap(find.byKey(const Key('rail-add')));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        // إغلاق المضيف قبل تبديل المقاس.
        // Close the host before switching sizes.
        await tester.tap(find.byKey(const Key('finish-w2')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('finish-w1')));
        await tester.pumpAndSettle();
      }

      tester.view.physicalSize = original;
      tester.view.devicePixelRatio = originalRatio;
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}

/// نافذة وهمية بسيطة: حقل نص وزر إنهاء وزر تعديل وزر تسمية — بلا شبكة.
/// A minimal stub window: a text field plus finish/dirty/name buttons — no network.
class _StubWindow extends StatefulWidget {
  final String sessionId;
  final VoidCallback onFinished;
  final ValueChanged<bool> onDirty;
  final ValueChanged<String> onCustomerNamed;
  final bool Function() onSaveRequested;
  final VoidCallback onSaveFinished;

  const _StubWindow({
    required this.sessionId,
    required this.onFinished,
    required this.onDirty,
    required this.onCustomerNamed,
    required this.onSaveRequested,
    required this.onSaveFinished,
  });

  @override
  State<_StubWindow> createState() => _StubWindowState();
}

class _StubWindowState extends State<_StubWindow> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      child: ListView(
        key: const PageStorageKey<String>('stub'),
        children: [
          TextField(
            key: Key('field-${widget.sessionId}'),
            controller: _controller,
          ),
          TextButton(
            key: Key('finish-${widget.sessionId}'),
            onPressed: widget.onFinished,
            child: const Text('finish'),
          ),
          TextButton(
            key: Key('dirty-${widget.sessionId}'),
            onPressed: () {
              setState(() {});
              widget.onDirty(true);
            },
            child: const Text('dirty'),
          ),
          TextButton(
            key: Key('name-${widget.sessionId}'),
            onPressed: () => widget.onCustomerNamed('عميل ${widget.sessionId}'),
            child: const Text('name'),
          ),
          TextButton(
            key: Key('hold-save-${widget.sessionId}'),
            onPressed: widget.onSaveRequested,
            child: const Text('hold-save'),
          ),
          TextButton(
            key: Key('request-save-${widget.sessionId}'),
            onPressed: () {
              if (widget.onSaveRequested()) widget.onSaveFinished();
            },
            child: const Text('request-save'),
          ),
          TextButton(
            key: Key('release-save-${widget.sessionId}'),
            onPressed: widget.onSaveFinished,
            child: const Text('release-save'),
          ),
        ],
      ),
    );
  }
}
