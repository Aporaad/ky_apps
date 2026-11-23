import 'package:excel/excel.dart';

import '../../data/models/finance_parse.dart';
import '../../data/models/journal_entry_model.dart';
import '../../data/models/voucher_model.dart';
import '../../data/repositories/finance_repository.dart';
import 'finance_document_fields.dart';
import 'finance_document_tables.dart';

/// مصنّفات Excel لقسم القيود والسندات: قيد واحد، سند واحد (بورقتَي السند والقيد).
/// Excel workbooks for the entries & vouchers module: one entry, one voucher (voucher and entry
/// sheets).
///
/// ── الورقة لا تحمل قائمة حقول رابعة: تُكتب نفس حقول `finance_document_fields` التي تعرضها
///    الشاشة ويطبعها PDF، بلا عناوين أقسام وبلا حقول محذوفة.
/// ── The workbook carries no fourth copy of the fields: it writes the very fields the screen
///    shows and the PDF prints — no section headings, no deleted fields.
///
/// ── الأرقام في جدول السطور تُكتب أرقاماً حقيقية (`DoubleCellValue`) لا نصاً، فيبقى الجمع
///    في Excel ممكناً؛ والنص العربي يُكتب كما هو والترميز مسؤولية الحزمة.
/// ── Table figures are written as true numbers so Excel can still sum them; Arabic text is
///    written as-is and encoding is the package's concern.

/// لون رأس جدول السطور في المصنّف — نفس لون رأس الجدول في الاستعراض
/// The workbook's table-header colour — the very colour the screen header uses.
final CellStyle _headerStyle = CellStyle(
  backgroundColorHex: ExcelColor.fromHexString('#F1F5F9'),
  fontColorHex: ExcelColor.fromHexString('#0F172A'),
  bold: true,
  horizontalAlign: HorizontalAlign.Center,
);

/// ورقة القيد: تعريفه وحقوله ثم سطورُه ثم سطر الإجمالي والتفقيط
/// The entry sheet: identity and fields, then its lines, then the total-with-words line.
List<int> buildFinanceEntryExcel({required JournalEntryDetail detail}) {
  final excel = Excel.createExcel();
  final sheet = excel['القيد'];

  _title(sheet, financeEntryDocumentTitle(detail.summary));
  _identity(sheet, financeEntryIdentity(detail));
  _fields(sheet, financeEntryFields(detail));

  final table = FinanceDocumentTable.entry(detail.lines, subDetails: true);
  _appendTable(
    sheet,
    table,
    totals: _entryTotalsRow(
      table,
      debit: detail.totals.debit,
      credit: detail.totals.credit,
      localDebit: detail.lines.fold<double>(
        0,
        (sum, line) => sum + line.localDebit,
      ),
      localCredit: detail.lines.fold<double>(
        0,
        (sum, line) => sum + line.localCredit,
      ),
    ),
  );

  _summary(sheet, financeEntrySummary(detail));
  if (detail.audit.createdByName != null) {
    _identity(sheet, [('أُنشئ بواسطة', detail.audit.createdByName!)]);
  }

  return _finish(excel);
}

/// ورقة السند: بياناته وسطوره، ثم ورقة قيده للمحاسب
/// The voucher sheet: the voucher and its lines, then its entry sheet for the accountant.
List<int> buildFinanceVoucherExcel({required VoucherDetail detail}) {
  final excel = Excel.createExcel();
  final sheet = excel['السند'];
  const template = FinanceDocumentTemplate.voucher;

  _title(sheet, financeVoucherDocumentTitle(detail.summary));
  _identity(sheet, financeVoucherIdentity(detail, template));
  _fields(sheet, financeVoucherFields(detail, template));

  final table = FinanceDocumentTable.voucher(detail.lines, subDetails: true);
  _appendTable(
    sheet,
    table,
    totals: _voucherTotalsRow(table, detail.summary.amount),
  );

  _summary(sheet, financeVoucherSummary(detail, template));
  if (detail.audit.createdByName != null) {
    _identity(sheet, [('أُنشئ بواسطة', detail.audit.createdByName!)]);
  }

  if (detail.entryLines.isNotEmpty) {
    final entryTable = FinanceDocumentTable.entry(
      detail.entryLines,
      subDetails: true,
    );
    _appendTable(
      excel['القيد'],
      entryTable,
      totals: _entryTotalsRow(
        entryTable,
        debit: detail.totals.debit,
        credit: detail.totals.credit,
        localDebit: detail.entryLines.fold<double>(
          0,
          (sum, line) => sum + line.localDebit,
        ),
        localCredit: detail.entryLines.fold<double>(
          0,
          (sum, line) => sum + line.localCredit,
        ),
      ),
    );
  }

  return _finish(excel);
}

/// صف المجاميع بعنوان كل عمود — لا بموضعه، لأن أعمدة الأجنبية تزيد وتنقص
/// The totals row built from each column's caption, not its index: the foreign-currency
/// columns come and go, and a fixed index would put a figure under the wrong heading.
List<String> _entryTotalsRow(
  FinanceDocumentTable table, {
  required double debit,
  required double credit,
  required double localDebit,
  required double localCredit,
}) => [
  for (final (index, column) in table.columns.indexed)
    switch (column.label) {
      'مدين' => _amount(debit),
      'دائن' => _amount(credit),
      'مدين محلي' => _amount(localDebit),
      'دائن محلي' => _amount(localCredit),
      _ => index == 0 ? 'المجموع' : '',
    },
];

/// صف مجاميع جدول السند: عمود المبلغ الوحيد في القيد يستقبل المجموع
/// The voucher table's totals row: its single amount column receives the total.
List<String> _voucherTotalsRow(FinanceDocumentTable table, double amount) => [
  for (final (index, column) in table.columns.indexed)
    switch (column.label) {
      'المبلغ' => _amount(amount),
      _ => index == 0 ? 'إجمالي المبلغ' : '',
    },
];

/// مبلغ كنص منسّق — القيم الرقمية الحقيقية يكتبها `_appendTable` في جدول السطور
/// A figure as display text; true numeric cells are written only inside the lines table.
String _amount(double value) => financeNumber(value);

/// عنوان الورقة في سطر وحده / the sheet's own title line
void _title(Sheet sheet, String title) {
  sheet.appendRow([TextCellValue(title)]);
  sheet.appendRow([]);
}

/// سطور «عنوان / قيمة» لشريط التعريف
/// Label/value lines for the identity strip.
void _identity(Sheet sheet, List<(String, String)> rows) {
  for (final (label, value) in rows) {
    if (value.trim().isEmpty || value.trim() == '—') continue;
    sheet.appendRow([TextCellValue(label), TextCellValue(value)]);
  }
}

/// حقول المستند مباشرة بلا عناوين أقسام — «عنوان / قيمة» لكل حقل مرئي
/// The document's fields shown directly with no section headings — one label/value row each.
void _fields(Sheet sheet, List<FinanceDocField> fields) {
  final visible = visibleFinanceFields(fields);
  if (visible.isEmpty) return;

  sheet.appendRow([]);
  for (final field in visible) {
    sheet.appendRow([TextCellValue(field.label), TextCellValue(field.value)]);
  }
}

/// سطر الخلاصة: الإجمالي ثم نصّه كتابةً على السطر نفسه
/// The summary line: the total, then its words on the same row.
void _summary(Sheet sheet, FinanceDocSummary summary) {
  sheet.appendRow([]);
  sheet.appendRow([
    TextCellValue(summary.label),
    TextCellValue(summary.value),
    TextCellValue('المبلغ كتابةً'),
    TextCellValue(summary.words),
  ]);
}

/// كتابة جدول مستند كامل: الرأس ثم الصفوف ثم صف المجاميع
/// Write one document table: head, rows, then the totals row.
void _appendTable(
  Sheet sheet,
  FinanceDocumentTable data, {
  List<String>? totals,
}) {
  // الأعمدة الرقمية وحدها تُكتب أرقاماً — والباقي نص كما هو
  // Only the numeric columns are written as numbers; everything else stays text.
  final numericColumns = {
    for (final (index, column) in data.columns.indexed)
      if (column.numeric) index,
  };

  final headerRow = sheet.maxRows;
  sheet.appendRow([
    for (final column in data.columns) TextCellValue(column.label),
  ]);
  // رأس الجدول بلون رأس الجدول على الشاشة نفسه — لا رأس أبيض بلا تمييز
  // The header row carries the screen's own header colour — no plain white head.
  for (var i = 0; i < data.columns.length; i++) {
    sheet
        .cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: headerRow))
        .cellStyle = _headerStyle;
  }

  for (final row in data.rows) {
    sheet.appendRow([
      for (var i = 0; i < data.columns.length; i++)
        _cell(i < row.length ? row[i] : '', numericColumns.contains(i)),
    ]);
  }

  if (totals != null) {
    final cells = <CellValue?>[];
    for (var i = 0; i < data.columns.length; i++) {
      final value = i < totals.length ? totals[i] : '';
      final number = numericColumns.contains(i)
          ? double.tryParse(value.replaceAll(',', ''))
          : null;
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
  if (excel.tables.containsKey('Sheet1') &&
      excel.tables['Sheet1']!.maxRows == 0) {
    excel.delete('Sheet1');
  }

  return excel.save() ?? <int>[];
}
