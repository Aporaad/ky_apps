import 'package:excel/excel.dart';

import '../../data/models/finance_parse.dart';
import '../../data/models/journal_entry_model.dart';
import '../../data/models/voucher_model.dart';
import 'finance_document_tables.dart';

/// مصنّفات Excel لقسم القيود والسندات: قيد واحد، سند واحد (بورقتَي السند والقيد)،
/// وقائمتا القيود والسندات.
/// Excel workbooks for the entries & vouchers module: one entry, one voucher (voucher and entry
/// sheets), and both list exports.
///
/// ── الأرقام تُكتب كأرقام (`DoubleCellValue`) لا كنص، فيبقى الجمع في Excel ممكناً؛ والنص
///    العربي يُكتب كما هو، والترميز مسؤولية الحزمة.
/// ── Figures are written as numbers (`DoubleCellValue`), never as text, so Excel can still sum
///    them; Arabic text is written as-is and encoding is the package's concern.

/// ورقة القيد: بطاقة القيد ثم السطور ثم المجاميع
/// The entry sheet: identity band, lines, totals.
List<int> buildFinanceEntryExcel({required JournalEntryDetail detail}) {
  final excel = Excel.createExcel();
  final sheet = excel['القيد'];

  _identity(sheet, 'قيد رقم', '${detail.summary.entryNo}');
  _identity(sheet, 'التاريخ', financeDisplayDate(detail.summary.date));
  _identity(sheet, 'النوع', detail.summary.typeName.isEmpty ? 'قيد يومية' : detail.summary.typeName);
  _identity(sheet, 'الحالة', detail.summary.isPosted ? 'مرحل' : 'مؤقت');
  _identity(sheet, 'المصدر', detail.summary.sourceName);
  _identity(sheet, 'البيان', detail.summary.details);
  sheet.appendRow([]);

  _appendTable(
    sheet,
    FinanceDocumentTable.entry(detail.lines, subDetails: true),
    totals: [
      'المجموع',
      '${detail.lines.length} سطر',
      '',
      financeNumber(detail.totals.debit),
      financeNumber(detail.totals.credit),
    ],
    numericColumns: const {'مدين', 'دائن', 'مدين محلي', 'دائن محلي', 'سعر الصرف'},
  );
  sheet.appendRow([]);
  _identity(sheet, 'المبلغ كتابةً', detail.amountWords);
  if (detail.audit.createdByName != null) {
    _identity(sheet, 'أُنشئ بواسطة', detail.audit.createdByName ?? '');
  }

  return _finish(excel);
}

/// ورقة السند: بيانات السند وسطوره، ثم ورقة قيده للمحاسب
/// The voucher sheet: the voucher and its lines, then its entry sheet for the accountant.
List<int> buildFinanceVoucherExcel({required VoucherDetail detail}) {
  final excel = Excel.createExcel();
  final sheet = excel['السند'];

  _identity(sheet, 'نوع السند', detail.summary.title);
  _identity(sheet, 'رقم السند', '${detail.summary.key.no}');
  _identity(sheet, 'السنة', '${detail.summary.key.year}');
  _identity(sheet, 'التاريخ', financeDisplayDate(detail.summary.date));
  _identity(sheet, 'رقم القيد', '${detail.summary.entryNo}');
  _identity(sheet, 'الحساب', '${detail.summary.accNo ?? ''} ${detail.summary.accName}');
  _identity(sheet, 'العملة', detail.summary.curName);
  _identity(sheet, 'المبلغ', financeNumber(detail.summary.amount));
  _identity(sheet, 'البيان', detail.summary.details);
  _identity(sheet, 'المبلغ كتابةً', detail.amountWords);
  if (detail.summary.key.source == VoucherSource.bank) {
    _identity(sheet, 'البنك', detail.summary.bankName ?? '');
    _identity(sheet, 'رقم الحوالة / الشيك', detail.summary.cheqNo ?? '');
    _identity(sheet, 'تاريخ الشيك', financeDisplayDate(detail.cheqDate));
    _identity(sheet, 'نوع الشيك', detail.cheqType == 2 ? 'شيك' : 'حوالة / إشعار');
    _identity(sheet, 'الاسم في الشيك', detail.nameInCheq ?? '');
  }
  _identity(sheet, 'الهاتف', detail.telNo ?? '');
  sheet.appendRow([]);

  _appendTable(
    sheet,
    FinanceDocumentTable.voucher(detail.lines, subDetails: true),
    totals: ['إجمالي المبلغ', '', financeNumber(detail.summary.amount)],
    numericColumns: const {'المبلغ'},
  );

  if (detail.entryLines.isNotEmpty) {
    final entry = excel['القيد'];
    _appendTable(
      entry,
      FinanceDocumentTable.entry(detail.entryLines, subDetails: true),
      totals: [
        'المجموع',
        '',
        '',
        financeNumber(detail.totals.debit),
        financeNumber(detail.totals.credit),
      ],
      numericColumns: const {'مدين', 'دائن', 'مدين محلي', 'دائن محلي', 'سعر الصرف'},
    );
  }

  return _finish(excel);
}

/// ورقة قائمة القيود — نفس أعمدة الشاشة
/// The entries list sheet — the screen's own columns.
List<int> buildFinanceEntriesExcel({
  required List<JournalEntrySummary> entries,
  String title = 'القيود العامة',
}) {
  final excel = Excel.createExcel();
  final sheet = excel[title.length > 31 ? title.substring(0, 31) : title];

  _appendTable(
    sheet,
    FinanceDocumentTable.entries(entries),
    totals: ['المجموع', '${entries.length} قيد', '', '', '', ''],
    numericColumns: const {'الإجمالي المحلي'},
  );

  return _finish(excel);
}

/// ورقة قائمة السندات — نفس أعمدة الشاشة
/// The vouchers list sheet — the screen's own columns.
List<int> buildFinanceVouchersExcel({
  required List<VoucherSummary> vouchers,
  String title = 'السندات',
}) {
  final excel = Excel.createExcel();
  final sheet = excel[title.length > 31 ? title.substring(0, 31) : title];

  _appendTable(
    sheet,
    FinanceDocumentTable.vouchers(vouchers),
    totals: ['المجموع', '${vouchers.length} سند', '', '', '', ''],
    numericColumns: const {'المبلغ'},
  );

  return _finish(excel);
}

/// سطر «عنوان / قيمة» في مقدمة الورقة
/// A label/value line at the top of a sheet.
void _identity(Sheet sheet, String label, String value) {
  sheet.appendRow([TextCellValue(label), TextCellValue(value)]);
}

/// كتابة جدول مستند كامل: الرأس ثم الصفوف ثم صف المجاميع
/// Write one document table: head, rows, then the totals row.
void _appendTable(
  Sheet sheet,
  FinanceDocumentTable data, {
  List<String>? totals,
  Set<String> numericColumns = const {},
}) {
  sheet.appendRow([for (final column in data.columns) TextCellValue(column.label)]);

  for (final row in data.rows) {
    sheet.appendRow([
      for (var i = 0; i < data.columns.length; i++)
        _cell(i < row.length ? row[i] : '', numericColumns.contains(data.columns[i].label)),
    ]);
  }

  if (totals != null) {
    final cells = <CellValue?>[];
    for (var i = 0; i < data.columns.length; i++) {
      final value = i < totals.length ? totals[i] : '';
      final numeric = numericColumns.contains(data.columns[i].label);
      final number = numeric ? double.tryParse(value.replaceAll(',', '')) : null;
      cells.add(number == null ? TextCellValue(value) : DoubleCellValue(number));
    }
    sheet.appendRow(cells);
  }
}

/// قيمة خانة واحدة: رقم حقيقي للأرقام، ونص لكل ما عداها
/// One cell value: a true number for figures, text for everything else.
CellValue _cell(Object value, bool numeric) {
  if (numeric && value is num) return DoubleCellValue(value.toDouble());
  final text = FinanceDocumentTable.text(value);
  if (numeric) {
    final number = double.tryParse(text.replaceAll(',', ''));
    if (number != null) return DoubleCellValue(number);
  }

  return TextCellValue(text);
}

/// الحفظ مع حذف الورقة الافتراضية الفارغة إن أمكن
/// Save, dropping the empty default sheet when the package allows it.
List<int> _finish(Excel excel) {
  if (excel.tables.containsKey('Sheet1') && excel.tables['Sheet1']!.maxRows == 0) {
    excel.delete('Sheet1');
  }

  return excel.save() ?? <int>[];
}
