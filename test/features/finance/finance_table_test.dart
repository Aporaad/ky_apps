import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/features/finance/data/models/journal_entry_model.dart';
import 'package:ky_apps/features/finance/data/models/voucher_model.dart';
import 'package:ky_apps/features/finance/presentation/utils/finance_document_tables.dart';
import 'package:ky_apps/features/finance/presentation/widgets/entry_lines_table.dart';

/// جدول سطور القيد: كل الأعمدة داخل عرض الشاشة، ورأس واحد ثابت لا يتكسّر
/// The entry lines table: every column inside the viewport, and one fixed header that never
/// breaks into several rows.
void main() {
  EntryLine line({
    required int accNo,
    required String accName,
    int curNo = 1,
    double debit = 0,
    double credit = 0,
    double price = 1,
    String subDetails = '',
    int? custNo,
    String? custName,
  }) => EntryLine(
    accNo: accNo,
    accName: accName,
    curNo: curNo,
    curName: curNo == 1 ? 'ريال يمني' : 'دولار أمريكي',
    debit: debit,
    credit: credit,
    price: price,
    localDebit: debit * price,
    localCredit: credit * price,
    subDetails: subDetails,
    custNo: custNo,
    custName: custName,
  );

  Future<void> pumpTable(WidgetTester tester, Widget child, double width) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar', 'SA'),
        supportedLocales: const [Locale('ar', 'SA')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder:
            (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.25)),
              child: child!,
            ),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: child,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a foreign entry keeps all ten columns on a 320px phone', (
    tester,
  ) async {
    final data = FinanceDocumentTable.entry([
      line(
        accNo: 12130001,
        accName: 'صندوق سعودي طويل الاسم للاختبار',
        curNo: 3,
        debit: 2750,
        price: 140,
        subDetails: 'بيان فرعي طويل بعض الشيء للاختبار',
        custNo: 9,
        custName: 'خالد',
      ),
      line(accNo: 31110001, accName: 'الحساب المقابل', credit: 385000),
    ]);

    await pumpTable(
      tester,
      FinanceDataTable(data: data, fontSize: 11),
      320,
    );

    // عشرة أعمدة، ومع ذلك لا تمرير جانبي ولا فائض تخطيط
    expect(data.columns, hasLength(10));
    for (final column in data.columns) {
      expect(find.text(column.label), findsOneWidget);
    }
    final horizontal = tester
        .widgetList<Scrollable>(find.byType(Scrollable))
        .where((scrollable) => scrollable.axis == Axis.horizontal);
    expect(horizontal, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the same table keeps its columns on a desktop width', (
    tester,
  ) async {
    final data = FinanceDocumentTable.entry([
      line(accNo: 12130001, accName: 'صندوق', curNo: 3, debit: 10, price: 140),
      line(accNo: 31110001, accName: 'مقابل', credit: 1400),
    ]);

    await pumpTable(
      tester,
      FinanceDataTable(data: data, fontSize: 11),
      1280,
    );

    for (final column in data.columns) {
      expect(find.text(column.label), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('the voucher table drops the debit/credit pair for one amount', (
    tester,
  ) async {
    final data = FinanceDocumentTable.voucher(const [
      VoucherLine(accNo: 31110001, accName: 'حساب', amount: 250),
    ]);

    await pumpTable(
      tester,
      FinanceDataTable(data: data, fontSize: 11),
      360,
    );

    final labels = data.columns.map((column) => column.label);
    expect(labels, contains('المبلغ'));
    expect(labels, isNot(contains('مدين')));
    expect(labels, isNot(contains('دائن')));
    expect(tester.takeException(), isNull);
  });
}
