import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/features/sales/presentation/widgets/sales_items_table.dart';

/// اختبارات جدول الأصناف — حارس ضد عاصفة أخطاء التخطيط التي تجمد الشاشة.
/// Sales items-table tests — a guard against the layout-exception storm that froze the screens.
///
/// ── السيناريو الذي أفسد التطبيق: الجدول داخل تمرير رأسي (ارتفاع غير مقيد) مع تمرير أفقي
///    داخلي (عرض غير مقيد) وصفوف `Expanded` — كانت الخلية تُخطَّط بقيود غير محدودة فينهار
///    الإطار مرات لا تُحصى وتتجمد الشاشة. كل اختبار هنا يمرر الجدول عبر القيود نفسها.
/// ── The scenario that broke the app: the table inside a vertical scroll (unbounded height)
///    with an inner horizontal scroll (unbounded width) and `Expanded` rows — the cells were
///    laid out under unbounded constraints, crashing the frame over and over and freezing the
///    screen. Every test here drives the table through the very same constraints.
void main() {
  const columns = ['م', 'الصنف', 'الكمية', 'السعر'];

  Future<void> pumpTable(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
    await tester.pump();
  }

  testWidgets(
    'lays out inside an unbounded-height vertical scroll — the freeze scenario',
    (tester) async {
      await pumpTable(
        tester,
        SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: SalesDataTable(
              columns: columns,
              rows: const [
                ['1', 'ثوب جاهز مؤقت', '2', '10,000'],
                ['2', 'لحافات رجالي كلاسيك', '1', '6,000'],
              ],
            ),
          ),
        ),
      );

      // بلا استثناء تخطيط واحد — الجدول يُخطَّط ويُرسم كاملاً.
      // Not a single layout exception — the table lays out and paints whole.
      expect(tester.takeException(), isNull);
      expect(find.text('ثوب جاهز مؤقت'), findsOneWidget);
      expect(find.text('لحافات رجالي كلاسيك'), findsOneWidget);
      expect(find.text('الصنف'), findsOneWidget);
    },
  );

  testWidgets(
    'a phone narrower than the minimum columns still lays out and scrolls',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await pumpTable(
        tester,
        SingleChildScrollView(
          child: SalesDataTable(
            columns: const ['رقم', 'التاريخ', 'العميل', 'الإجمالي', 'الصافي', 'المتبقي', 'الحالة'],
            rows: const [['21509 / 2026', '2026-10-30', 'عميل', '26,000', '25,000', '0', 'مسددة']],
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('21509 / 2026'), findsOneWidget);
      expect(find.text('الحالة'), findsOneWidget);
    },
  );

  testWidgets(
    'no rows announces it in place instead of an empty box',
    (tester) async {
      await pumpTable(
        tester,
        SingleChildScrollView(
          child: SalesDataTable(columns: columns, rows: const []),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('لا توجد أصناف مسجّلة'), findsOneWidget);
    },
  );
}
