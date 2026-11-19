import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/report_pdf_arabic.dart';
import '../../../../core/utils/report_pdf_invoice.dart';
import '../../../../core/utils/report_pdf_page.dart';
import '../../data/models/journal_entry_model.dart';
import '../../data/models/finance_parse.dart';
import '../providers/finance_doc_prefs_provider.dart';
import 'finance_document_fields.dart';
import 'finance_document_tables.dart';
import 'finance_format.dart';

/// عناصر التخطيط المشتركة بين مخرجات قسم القيود والسندات (PDF)
/// Shared layout atoms for the entries & vouchers PDF output.
///
/// ── الحقول والأقسام تُرسم بالمحرك الموحد `report_pdf_invoice.dart`: شريط عنوان ذهبي
///    حول نصه فقط، ثلاثة حقول في الصف فأكثر، عنوان أصغر وأبهت من القيمة، لا مربعات،
///    النص من اليمين لليسار، والسطور الطويلة تُقاس لتناسب عرضها بلا قصّ.
/// ── Fields and sections are drawn by the one shared engine (`report_pdf_invoice.dart`): a
///    gold caption band behind the title text only, at least three fields per row, a caption
///    smaller and lighter than its value, no separator boxes, right-to-left text, and long
///    lines sized to their width instead of being cut.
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

/// يبني أقسام المستند بلا مربعات: شريط عنوان لكل مجموعة ثم حقولها ثلاثة في الصف
/// Builds the document's sections with no boxes: a caption band per group, then its fields,
/// three or more per row — the same pixels the screen shows for the same data.
pw.Widget financePdfSections(List<FinanceDocSection> sections) => invoiceInfoBlock([
  for (final section in sections)
    InvoiceSection(section.title, [
      for (final field in section.visibleFields) _invoiceField(field),
    ]),
]);

/// تحويل حقل القسم إلى حقل القالب الموحد — بلا ترجمة منطق في الطريق
/// Maps a section field onto the shared template's field — no logic gets lost on the way.
InvoiceField _invoiceField(FinanceDocField field) => switch (field.style) {
  FinanceFieldStyle.key => InvoiceField.key(field.label, field.value),
  FinanceFieldStyle.accent => InvoiceField(
    field.label,
    field.value,
    emphasis: InvoiceFieldStyle.accent,
  ),
  FinanceFieldStyle.plain when field.fullLine => InvoiceField.fit(
    field.label,
    field.value,
  ),
  FinanceFieldStyle.plain => InvoiceField(
    field.label,
    field.value,
    flex: field.flex,
  ),
};

/// ترويسة بلا شعار: عنوان المستند وشريط تعريفه حين يُغلق المستخدم الترويسة الرسمية
/// A logo-less header: the document title and its one-line identity strip, used when the
/// official letterhead is off.
pw.Widget financePdfPlainHeader({
  required String title,
  String identity = '',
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
        if (identity.isNotEmpty) ...[
          pw.SizedBox(height: 4),
          invoiceMetaRow(rightText: identity),
        ],
      ],
    ),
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
///
/// ── الخط أكبر من السابقتين ومساحة الخلية أوسع: أرقام المحاسب تُقرأ أو تُخطأ، ولا
///    شيء هنا أصغر مما يُقاس على الشاشة نفسها.
/// ── A larger face and roomier cells than before: accounting figures are either read or
///    misread, and nothing here prints smaller than the screen shows it.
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
  // خط أوضح وحشو أوسع — النص يلتف داخل خليته ولا يُقطع أبداً
  // A clearer face and wider padding; text wraps inside its own cell and is never sliced.
  final cellFont = (fontSize * 0.85).clamp(7.5, 11.0);
  const cellPadding = pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5);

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
            pdfTh(column.label, fontSize: cellFont, padding: cellPadding),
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
                padding: cellPadding,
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
                padding: cellPadding,
                bold: true,
              ),
          ]),
        ),
    ],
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
