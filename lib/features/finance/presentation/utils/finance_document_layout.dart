import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/report_pdf_arabic.dart';
import '../../../../core/utils/report_pdf_page.dart';
import '../../data/models/journal_entry_model.dart';
import '../../data/models/finance_parse.dart';
import '../providers/finance_doc_prefs_provider.dart';
import 'finance_document_tables.dart';
import 'finance_format.dart';

/// عناصر التخطيط المشتركة بين مخرجات قسم القيود والسندات (PDF)
/// Shared layout atoms for the entries & vouchers PDF output.
///
/// ── كل دالة هنا تُعيد ويدجت PDF فقط وتبقى بلا حالة: القيد والسند والقوائم تركّب نفس
///    القطع، فتبقى الهوية البصرية واحدة مهما اختلف المستند.
/// ── Every helper returns a stateless PDF widget: the entry, the voucher and both lists
///    combine the same pieces, so the visual identity never depends on which document it is.
///
/// ── الأعمدة تُبنى بترتيب منطقي ثم تُعكس خلاياها: `pw.Table` يرسم يسار→يمين دائماً،
///    وعكس الخلايا هو ما يضع العمود الأول في أقصى اليمين كالشاشة.
/// ── Columns are built in logical order then their cells are reversed: `pw.Table` always paints
///    left-to-right, and reversing is what puts the first column at the right edge like the screen.

/// مقاس الورق المختار في تخصيص المستند
/// The paper size chosen in the document customisation.
PdfPageFormat financePdfFormat(FinanceDocPrefs prefs) =>
    prefs.paperSize == FinancePaperSize.a5
        ? PdfPageFormat.a5
        : PdfPageFormat.a4;

/// صف بيانات الترويسة: «عنوان: قيمة» مفصولة بخط عمودي — سطر واحد يُقصّ بالالتفاف
/// The header's meta row: «label: value» pairs separated by a rule — one line that wraps.
pw.Widget financePdfMetaRow(List<(String, String)> meta) {
  return pw.Wrap(
    spacing: 12,
    runSpacing: 2,
    children: [
      for (final (label, value) in meta)
        pw.Text(
          pdfArabic('$label: $value'),
          style: const pw.TextStyle(fontSize: 8),
          textDirection: kPdfShapedTextDirection,
        ),
    ],
  );
}

/// ترويسة بلا شعار: عنوان المستند وصف بياناته حين يُغلق المستخدم الترويسة الرسمية
/// A logo-less header: the document title and its meta row when the official letterhead is off.
pw.Widget financePdfPlainHeader({
  required String title,
  required List<(String, String)> meta,
}) {
  return pw.Container(
    margin: const pw.EdgeInsets.only(bottom: 8),
    padding: const pw.EdgeInsets.only(bottom: 6),
    decoration: const pw.BoxDecoration(
      border: pw.Border(
        bottom: pw.BorderSide(width: 1, color: ReportPdfColors.border),
      ),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Text(
          pdfArabic(title),
          style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold),
          textDirection: kPdfShapedTextDirection,
        ),
        pw.SizedBox(height: 4),
        financePdfMetaRow(meta),
      ],
    ),
  );
}

/// شبكة بيانات المستند: ثلاثة حقول في الصف، كلٌّ «عنوان: قيمة» في سطر واحد بلا مربعات
/// The document's identity grid: three fields per row, each a single «label: value» line and
/// no boxes between them.
///
/// ── المربعات حُذفت بالكامل: سطر واحد لكل حقل، وخط شعرّي وحيد يغلق الكتلة قبل الجدول —
///    نفس لغة قوالب فواتير المبيعات والمشتريات.
/// ── The boxes are gone entirely: one line per field and a single hairline closing the block
///    before the table — the same language the sales and purchase invoice templates now use.
pw.Widget financePdfInfoGrid(
  List<(String, String)> fields, {
  int perRow = 3,
  double fontSize = 8,
}) {
  pw.Widget cell(int index) {
    if (index >= fields.length) return pw.SizedBox();
    final (label, value) = fields[index];

    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 1.5),
      child: pw.Text(
        pdfArabic('$label: ${value.trim().isEmpty ? '—' : value}'),
        style: pw.TextStyle(fontSize: fontSize),
        textDirection: kPdfShapedTextDirection,
        textAlign: pw.TextAlign.right,
      ),
    );
  }

  final rows = <pw.Widget>[];
  for (var start = 0; start < fields.length; start += perRow) {
    final cells = <pw.Widget>[
      // خانات فارغة تُبقي الصف الأخير على نفس تقسيم ما قبله
      // Empty slots keep a short last row on the same column breaks as the others.
      for (var column = 0; column < perRow; column++)
        pw.Expanded(child: cell(start + column)),
    ];
    rows.add(
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: reversedCells(cells),
      ),
    );
  }
  if (rows.isEmpty) return pw.SizedBox();

  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      ...rows,
      pw.SizedBox(height: 4),
      pw.Divider(
        height: 0.5,
        thickness: 0.3,
        color: ReportPdfColors.border,
      ),
    ],
  );
}

/// أعمدة جدول المستند مطابقة لجدول الشاشة (نفس النِسَب والترتيب المنطقي)
/// The document table's columns, identical to the screen table (same weights, logical order).
List<PdfGridColumnSpec> financeColumnsFor(FinanceDocumentTable data) => [
  for (final column in data.columns)
    (label: column.label, weight: column.weight, numeric: column.numeric),
];

/// مواصفة عمود PDF — سجل بسيط يمنع تمرير أعمدة الشاشة إلى الطبقة المطبوعة
/// A PDF column spec — a plain record that keeps screen columns out of the print layer.
typedef PdfGridColumnSpec = ({String label, double weight, bool numeric});

/// جدول سطور القيد/السند مع صف مجاميع ختامي
/// The entry/voucher lines table with its closing totals row.
pw.Widget financePdfLinesTable({
  required FinanceDocumentTable table,
  required ({double debit, double credit, double localDebit, double localCredit})
  totals,
  double fontSize = 11,
  String totalsLabel = 'المجموع',
}) {
  final columns = financeColumnsFor(table);
  // قيمة كل خانة من صف المجاميع تُختار بعنوان عمودها لا بموضعه: ترتيب الأعمدة يتغيّر
  // حين تُضاف أعمدة العملة الأجنبية، والموضع الثابت كان سيضع الرقم تحت عمود خاطئ.
  // Every totals cell is chosen by its column's caption, not its index: the column set grows
  // when foreign lines appear, and a fixed index would put a figure under the wrong heading.
  String totalFor(String label, int index) => switch (label) {
    'مدين' => financeNumber(totals.debit),
    'دائن' => financeNumber(totals.credit),
    'مدين محلي' => financeNumber(totals.localDebit),
    'دائن محلي' => financeNumber(totals.localCredit),
    // جدول السند عمود مبلغ واحد لا مدين/دائن، ويُغذّى من نفس الحقل
    // The voucher table has a single amount column, fed from the same field.
    'المبلغ' => financeNumber(totals.debit),
    _ => index == 0 ? totalsLabel : '',
  };

  return financePdfTable(
    table: table,
    fontSize: fontSize,
    totalsRow: [
      for (var i = 0; i < columns.length; i++) totalFor(columns[i].label, i),
    ],
  );
}

/// جدول مستند عام: رأس ثم صفوف ثم صف مجاميع اختياري بترتيب الأعمدة المنطقي
/// A generic document table: head, rows, then an optional totals row in logical column order.
///
/// ── هذه هي الدالة الوحيدة التي تبني `pw.Table` في مخرجات القسم؛ تمرير صف المجاميع
///    بترتيب الأعمدة يمنع انحراف الأرقام عن رؤوسها عند تغيّر الأعمدة.
/// ── This is the single function that builds a `pw.Table` in this module's output; passing the
///    totals row in column order keeps every figure under its own heading when columns change.
pw.Widget financePdfTable({
  required FinanceDocumentTable table,
  double fontSize = 11,
  List<String>? totalsRow,
}) {
  final columns = financeColumnsFor(table);
  final cellFont = (fontSize * 0.72).clamp(6.0, 9.0);

  return pw.Table(
    border: pw.TableBorder.all(color: ReportPdfColors.border, width: 0.4),
    columnWidths: {
      for (var i = 0; i < columns.length; i++)
        i: pw.FlexColumnWidth(columns[i].weight),
    },
    children: [
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBg),
        children: reversedCells([
          for (final column in columns)
            pdfTh(column.label, fontSize: cellFont),
        ]),
      ),
      for (final (index, row) in table.rows.indexed)
        pw.TableRow(
          decoration: pw.BoxDecoration(
            color: index.isOdd ? ReportPdfColors.rowStripe : null,
          ),
          children: reversedCells([
            for (var i = 0; i < columns.length; i++)
              pdfTd(
                i < row.length ? FinanceDocumentTable.text(row[i]) : '',
                fontSize: cellFont,
                align:
                    columns[i].numeric
                        ? pw.TextAlign.center
                        : pw.TextAlign.right,
              ),
          ]),
        ),
      if (totalsRow != null)
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: ReportPdfColors.rowStripe),
          children: reversedCells([
            for (var i = 0; i < columns.length; i++)
              pdfTd(
                i < totalsRow.length ? totalsRow[i] : '',
                fontSize: cellFont,
                bold: true,
              ),
          ]),
        ),
    ],
  );
}

/// شريط المجاميع: مدين ودائن وحالة التوازن — مطابق لشريط الشاشة
/// The totals band: debit, credit and the balance verdict — matching the screen's band.
pw.Widget financePdfTotalsBand({
  required String leftLabel,
  required double leftValue,
  required String rightLabel,
  required double rightValue,
  required bool balanced,
}) {
  final difference = financeRound(leftValue - rightValue);

  pw.Widget cell(String label, String value, {PdfColor? color}) => pw.Expanded(
    child: pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: ReportPdfColors.border, width: 0.4),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            pdfArabic(label),
            style: const pw.TextStyle(
              fontSize: 7,
              color: ReportPdfColors.subtleText,
            ),
            textDirection: kPdfShapedTextDirection,
          ),
          pw.Text(
            pdfArabic(value),
            style: pw.TextStyle(
              fontSize: 9.5,
              fontWeight: pw.FontWeight.bold,
              color: color ?? PdfColors.black,
            ),
            textDirection: kPdfShapedTextDirection,
          ),
        ],
      ),
    ),
  );

  // `pw.Row` لا يعرف اتجاه الصفحة: يُرسم دائماً يسار→يمين، فتُعكس الخلايا ليقع
  // عنوان المدين في أقصى اليمين كما على الشاشة.
  // `pw.Row` ignores the page direction and always paints left-to-right, so the cells are
  // reversed to put the debit label at the right edge, exactly as the screen does.
  return pw.Row(
    children: [
      cell(
        balanced ? 'متوازن' : 'الفرق',
        balanced ? 'نعم' : financeNumber(difference),
        color: balanced ? const PdfColor.fromInt(0xFF047857) : ReportPdfColors.dangerRed,
      ),
      pw.SizedBox(width: 4),
      cell(rightLabel, financeNumber(rightValue)),
      pw.SizedBox(width: 4),
      cell(leftLabel, financeNumber(leftValue)),
    ],
  );
}

/// صندوق التفقيط: «المبلغ كتابةً» بنص يلتف كاملاً — لا يُقصّ ولا يُصغَّر
/// The amount-in-words box: full wrapping text, never clipped nor shrunk.
pw.Widget financePdfWordsBox(String words, {String label = 'المبلغ كتابةً'}) {
  return pw.Container(
    width: double.infinity,
    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: ReportPdfColors.border, width: 0.4),
      color: ReportPdfColors.rowStripe,
    ),
    child: pw.RichText(
      text: pw.TextSpan(
        children: [
          pw.TextSpan(
            text: pdfArabic('$label: '),
            style: const pw.TextStyle(
              fontSize: 7.5,
              color: ReportPdfColors.subtleText,
            ),
          ),
          pw.TextSpan(
            text: pdfArabic(words.isEmpty ? '—' : words),
            style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
          ),
        ],
      ),
      textDirection: kPdfShapedTextDirection,
    ),
  );
}

/// سطر التدقيق: من أنشأ القيد ومن عدّله آخر مرة
/// The audit line: who created the entry and who last updated it.
pw.Widget financePdfAuditLine(FinanceAudit audit) {
  final parts = <String>[
    if (audit.createdByName != null)
      'أُنشئ بواسطة: ${audit.createdByName}'
          '${audit.createdOn == null ? '' : ' — ${financeAuditStamp(audit.createdOn!)}'}',
    if (audit.updatedByName != null)
      'آخر تعديل: ${audit.updatedByName}'
          '${audit.updatedOn == null ? '' : ' — ${financeAuditStamp(audit.updatedOn!)}'}',
  ];

  return pw.Text(
    pdfArabic(parts.isEmpty ? '—' : parts.join('    |    ')),
    style: const pw.TextStyle(
      fontSize: 7,
      color: ReportPdfColors.subtleText,
    ),
    textDirection: kPdfShapedTextDirection,
  );
}

/// صيغة زمن التدقيق كما يكتبها الخادم (بلا ثوانٍ) — تُعاد تنسيقها للعرض فقط
/// The audit timestamp as the server writes it (no seconds), reformatted for display only.

/// خانة توقيع واحدة في المستندات التي لا تحمل إشعار المراجعة (السندات)
/// One signature slot for documents without the review notice (vouchers).
pw.Widget financePdfSignatureSlot(String label) => pw.Column(
  children: [
    pw.Container(width: 110, height: 0.5, color: PdfColors.grey600),
    pw.SizedBox(height: 3),
    pw.Text(
      pdfArabic(label),
      style: const pw.TextStyle(fontSize: 8),
      textDirection: kPdfShapedTextDirection,
    ),
  ],
);
