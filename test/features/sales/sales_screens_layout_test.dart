import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/features/auth/data/models/permission_snapshot_model.dart';
import 'package:ky_apps/features/auth/presentation/providers/auth_notifier.dart';
import 'package:ky_apps/features/sales/data/models/sales_invoice_detail_model.dart';
import 'package:ky_apps/features/sales/data/models/sales_invoice_summary_model.dart';
import 'package:ky_apps/features/sales/data/models/sales_report_model.dart';
import 'package:ky_apps/features/sales/data/models/sales_return_model.dart';
import 'package:ky_apps/features/sales/presentation/providers/sales_providers.dart';
import 'package:ky_apps/features/sales/presentation/screens/sales_invoice_view_screen.dart';
import 'package:ky_apps/features/sales/presentation/screens/sales_reports_screen.dart';
import 'package:ky_apps/features/sales/presentation/screens/sales_return_view_screen.dart';

/// اختبارات تخطيط شاشات الاستعراض والتقارير — حارس تجميد الشاشة.
/// The view/report screens' layout tests — a guard against the screen freeze.
///
/// ── السيناريو الذي أبلغ عنه المستخدم: فتح تفاصيل فاتورة أو مردود أو تقارير المبيعات
///    كان يجمّد التطبيق فوراً بسبب جدول الأصناف المشترك (قيود عرض غير محدودة على صفوف
///    `Expanded` داخل تمرير أفقي). هذه الاختبارات تفتح الشاشات الثلاث نفسها ببيانات حقيقية
///    وتتأكد من اكتمال الإطار بلا استثناء تخطيط واحد.
/// ── The user's reported scenario: opening an invoice detail, a return detail or the reports
///    screen froze the app instantly, caused by the shared items table (unbounded width hitting
///    `Expanded` rows inside a horizontal scroll). These tests open the very same three screens
///    with real data and require the frame to complete with no layout exception at all.
class _StubAuthNotifier extends AuthNotifier {
  _StubAuthNotifier(this._initial);

  final AuthState _initial;

  @override
  AuthState build() => _initial;
}

/// مدير تقرير ثابت — يجعل الشاشة تفتح بلا حوار معطيات وبلا شبكة.
/// A fixed report manager — the screen opens without the params dialog and without a network.
class _StubReportNotifier extends SalesReportNotifier {
  _StubReportNotifier(this._initial);

  final SalesReportState _initial;

  @override
  SalesReportState build() => _initial;
}

AuthState _adminState() {
  return const AuthState(isAuthenticated: true).withPermissions(
    PermissionSnapshot(userId: 1, isAdmin: true, permissions: const []),
  );
}

SalesInvoiceDetail _invoiceDetail() {
  return SalesInvoiceDetail(
    billNo: 21509,
    year: 2026,
    manualBillNo: 6575,
    billType: 1,
    date: '2026-10-30',
    custName: 'مبيعات نقدية',
    createdByName: 'توهيب',
    note: 'عليكم فاتورة مبيعات نقدية رقم 6575',
    storeNo: 1,
    branchNo: 1,
    curNo: 1,
    curName: 'يمني',
    total: 26000,
    discount: 1000,
    net: 25000,
    amountPaid: 25000,
    remaining: 0,
    paymentStatus: SalesPaymentStatus.paid,
    lines: const [
      SalesInvoiceLine(
        seq: 25844,
        sanfNo: 2112,
        sanfName: 'ثوب جاهز مؤقت',
        qty: 2,
        cap: 1,
        pcs: 2,
        price: 10000,
        total: 20000,
      ),
      SalesInvoiceLine(
        seq: 25845,
        sanfNo: 2085,
        sanfName: 'لحافات رجالي كلاسيك',
        qty: 1,
        cap: 1,
        pcs: 1,
        price: 6000,
        discountRate: 16.67,
        discount: 1000,
        total: 6000,
      ),
    ],
  );
}

SalesReturnDetail _returnDetail() {
  return SalesReturnDetail(
    returnNo: 3311,
    year: 2026,
    manualReturnNo: 900,
    billNo: 21509,
    billYear: 2026,
    billType: 1,
    date: '2026-10-31',
    custName: 'مبيعات نقدية',
    storeNo: 1,
    net: 2000,
    lines: const [
      SalesReturnLine(
        seq: 25901,
        sanfNo: 2112,
        sanfName: 'ثوب جاهز مؤقت',
        qty: 1,
        cap: 1,
        pcs: 1,
        price: 10000,
        total: 10000,
      ),
    ],
  );
}

const _report = SalesReport(
  summary: SalesReportSummary(
    billsCount: 2,
    returnsCount: 1,
    total: 26000,
    discount: 1000,
    net: 25000,
    paid: 25000,
    returnsTotal: 2000,
    netAfterReturns: 23000,
  ),
  byStatus: [SalesReportSlice(key: 'مدفوعة', count: 2, amount: 25000)],
  byBillType: [
    SalesReportSlice(key: 'نقدي', count: 1, amount: 15000),
    SalesReportSlice(key: 'آجل', count: 1, amount: 8000),
    SalesReportSlice(key: 'متعدد', count: 1, amount: 2000),
  ],
  byCategory: [SalesReportSlice(key: 'أثواب', count: 2, amount: 25000)],
  byPeriod: [SalesReportSlice(key: '2026-10', count: 2, amount: 26000)],
  mainGroupsStats: [
    SalesReportGroupStat(
      id: 1,
      name: 'مجموعة 1',
      salesCount: 2,
      netAmount: 15000,
    ),
    SalesReportGroupStat(
      id: 2,
      name: 'مجموعة 2',
      salesCount: 1,
      netAmount: 10000,
    ),
  ],
  subGroupsStats: [
    SalesReportGroupStat(
      id: 10,
      name: 'فرعية 1',
      salesCount: 2,
      netAmount: 15000,
    ),
    SalesReportGroupStat(
      id: 11,
      name: 'فرعية 2',
      salesCount: 1,
      netAmount: 10000,
    ),
  ],
  topItems: [
    SalesReportRank(
      label: 'ثوب جاهز مؤقت',
      value: 20000,
      count: 2,
      billsCount: 2,
      qty: 4,
    ),
  ],
  rows: [
    SalesReportRow(
      billNo: 21509,
      year: 2026,
      date: '2026-10-30',
      custName: 'مبيعات نقدية',
      total: 26000,
      discount: 1000,
      net: 25000,
      remaining: 0,
      paymentStatus: SalesPaymentStatus.paid,
    ),
  ],
  returnRows: [
    SalesReportReturnRow(
      returnNo: 3311,
      year: 2026,
      date: '2026-10-31',
      custName: 'عميل مرتجع',
      total: 2000,
      discount: 0,
      net: 2000,
      billType: 1,
    ),
  ],
);

// ── لا غلاف مشترك هنا لأن نوع التجاوزات `Override` لا يُصدَّر من flutter_riverpod 3؛
//    كل اختبار يبني `ProviderScope` الخاص به، والنوع يُستنتج تلقائياً من الحرفي.
// ── No shared wrapper here because the `Override` type is not exported by flutter_riverpod 3;
//    each test builds its own ProviderScope and the type is inferred from the literal.
void main() {
  testWidgets(
    'the invoice view renders its whole sheet without a layout exception',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authNotifierProvider.overrideWith(
              () => _StubAuthNotifier(_adminState()),
            ),
            salesInvoiceDetailProvider(
              const SalesBillKey(billNo: 21509, year: 2026),
            ).overrideWith((ref) async => _invoiceDetail()),
          ],
          child: MaterialApp(
            home: const SalesInvoiceViewScreen(
              billKey: SalesBillKey(billNo: 21509, year: 2026),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('ثوب جاهز مؤقت'), findsOneWidget);
      expect(find.text('لحافات رجالي كلاسيك'), findsOneWidget);
      expect(find.text('الأصناف (2)'), findsOneWidget);
    },
  );

  testWidgets(
    'the return view renders its whole sheet without a layout exception',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authNotifierProvider.overrideWith(
              () => _StubAuthNotifier(_adminState()),
            ),
            salesReturnDetailProvider(
              const SalesReturnKey(returnNo: 3311, year: 2026),
            ).overrideWith((ref) async => _returnDetail()),
          ],
          child: MaterialApp(
            home: const SalesReturnViewScreen(
              returnKey: SalesReturnKey(returnNo: 3311, year: 2026),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('ثوب جاهز مؤقت'), findsOneWidget);
    },
  );

  testWidgets(
    'the reports screen lays out its stats, charts and table without a freeze',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authNotifierProvider.overrideWith(
              () => _StubAuthNotifier(_adminState()),
            ),
            salesReportProvider.overrideWith(
              () => _StubReportNotifier(
                const SalesReportState(
                  report: _report,
                  params: SalesReportParams(
                    mainGroups: [1, 2],
                    subGroups: [10, 11],
                    periodType: 'weekly',
                  ),
                ),
              ),
            ),
          ],
          child: const MaterialApp(home: SalesReportsScreen()),
        ),
      );

      // الشاشة تفتح بلا حوار لأن التقرير جاهز؛ انتظر اكتمال الإطار كاملاً.
      // The screen opens without the dialog because a report is ready; wait for the whole frame.
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('قيمة المردود'), findsOneWidget);
      expect(find.text('التوزيع حسب نوع الفاتورة'), findsOneWidget);
      expect(find.text('التوزيع حسب الفئة'), findsOneWidget);
      expect(find.text('المبيعات حسب الفترة'), findsOneWidget);
      expect(find.text('المجموعات الرئيسية (2)'), findsOneWidget);
      expect(find.text('المجموعات الفرعية (2)'), findsOneWidget);
      expect(find.text('21509 / 2026'), findsOneWidget);
      expect(find.text('3311 / 2026'), findsOneWidget);
    },
  );
}
