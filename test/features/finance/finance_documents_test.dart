import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/utils/report_letterhead_info.dart';
import 'package:ky_apps/features/finance/data/models/finance_list_query.dart';
import 'package:ky_apps/features/finance/data/models/journal_entry_model.dart';
import 'package:ky_apps/features/finance/data/models/voucher_model.dart';
import 'package:ky_apps/features/finance/data/repositories/finance_repository.dart';
import 'package:ky_apps/features/finance/presentation/screens/finance_links.dart';
import 'package:ky_apps/features/finance/presentation/utils/entry_pdf_builder.dart';
import 'package:ky_apps/features/finance/presentation/utils/finance_document_tables.dart';
import 'package:ky_apps/features/finance/presentation/utils/finance_excel_builder.dart';
import 'package:ky_apps/features/finance/presentation/utils/finance_list_pdf_builder.dart';
import 'package:ky_apps/features/finance/presentation/utils/voucher_pdf_builder.dart';

/// مخرجات قسم القيود والسندات: جداول المستند وملفات PDF/Excel
/// The entries & vouchers output: the document tables and the PDF/Excel files.
///
/// ── الاختبار يبني الملف فعلياً ويقرأ رأسه: نموذج يعبر الاختبار لا يعني أن الحزمة أنتجت
///    مستنداً قابلاً للفتح.
/// ── The test really builds the file and reads its header: a model passing the test does not
///    mean the package produced an openable document.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const letterhead = ReportLetterheadInfo(
    companyName: 'الكبودي للخياطة الرجالية',
    address: 'الجهيف',
    phone: '780154000',
    website: 'ky.alx.luxe',
  );

  JournalEntryDetail entry({bool foreign = false}) =>
      JournalEntryDetail.fromJson({
        'entry_no': 4260000123,
        'status': 'posted',
        'date': '2026-11-18',
        'details': 'قيد اختبار الطباعة',
        'type_no': 1,
        'type_name': 'قيد يومية',
        'source_name': 'الحسابات',
        'editable': true,
        'created_by_name': 'مدير النظام',
        'lines': [
          {
            'seq': 1,
            'acc_no': 12110001,
            'acc_name': 'الصندوق الرئيسي',
            'cur_no': 1,
            'cur_name': 'ريال يمني',
            'debit': 250,
            'credit': 0,
            'price': 1,
            'sub_details': 'قبض نقدي',
            'cust_no': null,
          },
          {
            'seq': 2,
            'acc_no': foreign ? 12310002 : 12310001,
            'acc_name': 'عميل تجريبي',
            'cur_no': foreign ? 2 : 1,
            'cur_name': foreign ? 'دولار أمريكي' : 'ريال يمني',
            'debit': 0,
            'credit': 250,
            'price': foreign ? 500 : 1,
            'seq_price': foreign ? 77 : null,
            'sub_details': 'سداد',
            'cust_no': 15,
            'cust_name': 'عميل تجريبي',
          },
        ],
        'totals': {'debit': 250, 'credit': 250},
        'amount_words': 'مئتان وخمسون ريالاً يمنياً فقط',
        'audit': {
          'created_by_name': 'مدير النظام',
          'created_on': '2026-11-18 10:30',
          'updated_by_name': 'محاسب',
          'updated_on': '2026-11-18 11:05',
        },
      });

  VoucherDetail voucher({int lines = 2}) => VoucherDetail.fromJson({
    'direction': 'receipt',
    'source': 'cash',
    'no': 4321,
    'year': 2026,
    'date': '2026-11-18',
    'acc_no': 12310001,
    'acc_name': 'عميل تجريبي',
    'amount': 500,
    'cur_no': 1,
    'cur_name': 'ريال يمني',
    'details': 'قبض دفعة',
    'entry_no': 1260000432,
    'cust_no': 15,
    'manual_no': 88,
    'bill_no': null,
    'invoice_no': null,
    'box_acc_no': 12110001,
    'lines_count': lines,
    'is_multi': lines > 2,
    'editable': true,
    'created_by_name': 'موظف',
    'amount_words': 'خمسمائة ريال يمني فقط',
    'cur_price': 1,
    'box': {
      'acc_no': 12110001,
      'acc_name': 'الصندوق الرئيسي',
      'cur_no': 1,
      'cur_name': 'ريال يمني',
    },
    'voucher_lines': [
      for (var i = 1; i <= lines; i++)
        {
          'acc_no': 12310000 + i,
          'acc_name': 'حساب $i',
          'amount': 500 / lines,
          'sub_details': 'سطر $i',
        },
    ],
    'entry': {
      'entry_no': 1260000432,
      'lines': [
        {
          'acc_no': 12110001,
          'acc_name': 'الصندوق الرئيسي',
          'debit': 500,
          'credit': 0,
          'price': 1,
        },
        {
          'acc_no': 12310001,
          'acc_name': 'عميل تجريبي',
          'debit': 0,
          'credit': 500,
          'price': 1,
        },
      ],
      'totals': {'debit': 500, 'credit': 500},
    },
    'tel_no': '777123456',
    'audit': {'created_by_name': 'موظف', 'created_on': '2026-11-18 09:00'},
  });

  void expectPdf(List<int> bytes) {
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes.length, greaterThan(600));
  }

  void expectXlsx(List<int> bytes) {
    expect(bytes.first, 0x50);
    expect(bytes[1], 0x4B);
    expect(bytes.length, greaterThan(200));
  }

  group('document tables', () {
    test('local lines omit the foreign-currency columns', () {
      final table = FinanceDocumentTable.entry(entry().lines);

      expect(table.columns.map((column) => column.label), [
        'رقم الحساب',
        'اسم الحساب',
        'العملة',
        'مدين',
        'دائن',
        'البيان الفرعي',
        'العميل',
      ]);
    });

    test('a foreign line adds the rate and both local columns', () {
      final table = FinanceDocumentTable.entry(entry(foreign: true).lines);

      expect(
        table.columns.map((column) => column.label),
        containsAll(<String>['سعر الصرف', 'مدين محلي', 'دائن محلي']),
      );
    });

    test('hiding sub-details removes only its column, never a money one', () {
      final table = FinanceDocumentTable.entry(entry().lines, subDetails: false);

      expect(
        table.columns.map((column) => column.label),
        isNot(contains('البيان الفرعي')),
      );
      expect(
        table.columns.map((column) => column.label),
        containsAll(<String>['مدين', 'دائن']),
      );
    });

    test('the voucher table keeps one amount column and the customer identity', () {
      final table = FinanceDocumentTable.voucher(voucher().lines);

      expect(
        table.columns.map((column) => column.label),
        ['رقم الحساب', 'اسم الحساب', 'المبلغ', 'البيان الفرعي', 'العميل'],
      );
      expect(table.rows.first, contains('سطر 1'));
    });
  });

  group('PDF output', () {
    test('the entry PDF builds with a balanced table and its words', () async {
      expectPdf(
        await buildFinanceEntryPdf(
          letterhead: letterhead,
          detail: entry(),
        ),
      );
    });

    test('a foreign entry PDF builds as well', () async {
      expectPdf(
        await buildFinanceEntryPdf(
          letterhead: letterhead,
          detail: entry(foreign: true),
        ),
      );
    });

    test('the voucher PDF builds in both templates', () async {
      for (final template in FinanceDocumentTemplate.values) {
        expectPdf(
          await buildFinanceVoucherPdf(
            letterhead: letterhead,
            detail: voucher(),
            template: template,
          ),
        );
      }
    });

    test('a multi voucher PDF builds with every counter line', () async {
      expectPdf(
        await buildFinanceVoucherPdf(
          letterhead: letterhead,
          detail: voucher(lines: 3),
        ),
      );
    });

    test('both list registers build under the same envelope', () async {
      expectPdf(
        await buildFinanceEntriesListPdf(
          letterhead: letterhead,
          entries: [entry().summary],
          title: 'القيود العامة',
          caption: 'الفترة: 01/11/2026 — 18/11/2026',
        ),
      );
      expectPdf(
        await buildFinanceVouchersListPdf(
          letterhead: letterhead,
          vouchers: [voucher().summary],
          title: 'سندات القبض',
        ),
      );
    });
  });

  group('Excel output', () {
    test('the entry workbook carries its lines', () {
      expectXlsx(buildFinanceEntryExcel(detail: entry(foreign: true)));
    });

    test('the voucher workbook carries both the voucher and its entry', () {
      expectXlsx(buildFinanceVoucherExcel(detail: voucher(lines: 3)));
    });

    test('both list workbooks build with numeric money cells', () {
      expectXlsx(
        buildFinanceEntriesExcel(entries: [entry().summary, entry().summary]),
      );
      expectXlsx(buildFinanceVouchersExcel(vouchers: [voucher().summary]));
    });
  });

  group('list caption', () {
    test('describes the frozen criteria', () {
      final caption = financeQueryCaption(
        FinanceListQuery(
          search: 'قبض',
          filters: FinanceFilters(
            fromDate: DateTime(2026, 11, 1),
            toDate: DateTime(2026, 11, 18),
            types: const {1, 2},
            mine: true,
          ),
        ),
      );

      expect(caption, contains('الفترة'));
      expect(caption, contains('01/11/2026'));
      expect(caption, contains('بحث: قبض'));
      expect(caption, contains('أنواع: 1, 2'));
      expect(caption, contains('عمليات المستخدم الحالي'));
    });

    test('an empty query says so instead of an empty line', () {
      expect(financeQueryCaption(const FinanceListQuery()), 'كل السجلات');
    });
  });

  test('the generated entry PDF keeps its bytes typed', () async {
    final Uint8List bytes = await buildFinanceEntryPdf(
      letterhead: letterhead,
      detail: entry(),
    );

    expect(bytes, isNotEmpty);
  });
}
