import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/utils/report_pdf_arabic.dart';
import '../../../../core/utils/report_pdf_fonts.dart';
import '../../../../core/utils/report_pdf_letterhead.dart';
import '../../../../core/utils/report_pdf_page.dart';
import '../utils/account_tree_flatten.dart';

/// يبني تقرير PDF للشجرة المحاسبية (A4 عمودي) من قائمة الصفوف المسطّحة.
/// `pw.Table` يرسم الخلايا يسار→يمين، لذلك تعكس الخلايا والعروض لعرض الرقم يميناً.
Future<Uint8List> buildAccountTreePdf({
  required ReportLetterheadInfo letterhead,
  required List<AccountTreeRow> rows,
  required String title,
  String? periodLabel,
}) async {
  final theme = await ReportPdfFonts.theme();
  final doc = pw.Document(theme: theme);
  final logo = await loadPdfLetterheadLogo(height: 42);
  final dataRows = rows
      .where(
        (r) =>
            r.kind == AccountTreeRowKind.structural ||
            r.kind == AccountTreeRowKind.leaf,
      )
      .toList();

  doc.addPage(
    pw.MultiPage(
      maxPages: kReportPdfMaxPages,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(18),
      textDirection: pw.TextDirection.rtl,
      header: (context) => buildReportPdfHeader(
        letterhead: letterhead,
        title: title,
        logo: logo,
        metaSection: _metaSection(periodLabel, dataRows.length),
      ),
      footer: (context) => buildReportPdfFooter(context),
      build: (context) => [_table(dataRows), pw.SizedBox(height: 12), pdfSignatures()],
    ),
  );

  return doc.save();
}

pw.Widget _metaSection(String? periodLabel, int count) {
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      pw.Text(
        pdfArabic('عدد الأسطر: $count'),
        style: const pw.TextStyle(fontSize: 10),
        textDirection: kPdfShapedTextDirection,
        textAlign: pw.TextAlign.right,
      ),
      if (periodLabel != null) ...[
        pw.SizedBox(height: 2),
        pw.Text(
          pdfArabic('فترة الأرصدة: $periodLabel'),
          style: const pw.TextStyle(fontSize: 10),
          textDirection: kPdfShapedTextDirection,
          textAlign: pw.TextAlign.right,
        ),
      ],
    ],
  );
}

// الترتيب المنطقي من اليمين: الرقم | الاسم | المستوى | مدين | دائن | الأصلي | المحلي.
pw.Widget _table(List<AccountTreeRow> rows) {
  const cellFont = 8.0;
  pw.TableRow headerRow() => pw.TableRow(
    decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBg),
    children: reversedCells([
      pdfTh('الرقم', fontSize: 8.5),
      pdfTh('الاسم', fontSize: 8.5),
      pdfTh('المستوى', fontSize: 8.5),
      pdfTh('مدين', fontSize: 8.5),
      pdfTh('دائن', fontSize: 8.5),
      pdfTh('الرصيد الأصلي', fontSize: 8.5),
      pdfTh('المقابل المحلي', fontSize: 8.5),
    ]),
  );

  pw.TableRow bodyRow(AccountTreeRow row) {
    final localBalance = row.localBalance ?? 0;
    final originalBalance = row.originalBalance;
    final isLeaf = row.kind == AccountTreeRowKind.leaf;
    final nameCell = pw.Padding(
      padding: pw.EdgeInsets.only(right: row.depth * 8, left: 3, top: 2, bottom: 2),
      child: pw.Text(
        pdfArabic(row.title),
        style: pw.TextStyle(
          fontSize: cellFont,
          fontWeight: isLeaf ? pw.FontWeight.normal : pw.FontWeight.bold,
        ),
        textDirection: kPdfShapedTextDirection,
        textAlign: pw.TextAlign.right,
      ),
    );

    return pw.TableRow(
      children: reversedCells([
        _textCell(row.code, direction: pw.TextDirection.ltr, align: pw.TextAlign.center),
        nameCell,
        _textCell(
          pdfArabic(row.levelLabel),
          direction: kPdfShapedTextDirection,
          align: pw.TextAlign.center,
        ),
        _amountCell(_amt(row.debit)),
        _amountCell(_amt(row.credit)),
        _amountCell(
          originalBalance == null ? '' : _amt(originalBalance),
          color: originalBalance == null || originalBalance.abs() < 0.005
              ? PdfColors.grey600
              : (originalBalance > 0 ? PdfColors.green800 : PdfColors.red800),
        ),
        _amountCell(
          _amt(localBalance),
          color: localBalance.abs() < 0.005
              ? PdfColors.grey600
              : (localBalance > 0 ? PdfColors.green800 : PdfColors.red800),
        ),
      ]),
    );
  }

  return pw.Table(
    border: pw.TableBorder.all(color: ReportPdfColors.border, width: 0.4),
    columnWidths: reversedColumnWidths(const [
      pw.FlexColumnWidth(1.0), // الرقم
      pw.FlexColumnWidth(3.2), // الاسم
      pw.FlexColumnWidth(0.8), // المستوى
      pw.FlexColumnWidth(1.1), // مدين
      pw.FlexColumnWidth(1.1), // دائن
      pw.FlexColumnWidth(1.25), // الرصيد الأصلي
      pw.FlexColumnWidth(1.25), // المقابل المحلي
    ]),
    children: [headerRow(), ...rows.map(bodyRow)],
  );
}

pw.Widget _textCell(
  String text, {
  required pw.TextDirection direction,
  required pw.TextAlign align,
}) => pw.Padding(
  padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2),
  child: pw.Text(
    text,
    style: const pw.TextStyle(fontSize: 8),
    textDirection: direction,
    textAlign: align,
  ),
);

pw.Widget _amountCell(String text, {PdfColor? color}) => pw.Padding(
  padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2),
  child: text.isEmpty
      ? pw.SizedBox()
      : pw.Text(
          text,
          style: pw.TextStyle(
            fontSize: 8,
            fontWeight: pw.FontWeight.bold,
            color: color ?? PdfColors.black,
          ),
          textDirection: pw.TextDirection.ltr,
          textAlign: pw.TextAlign.left,
        ),
);

String _amt(num? value) {
  if (value == null || value.abs() < 0.005) return '—';
  return formatTreeAmount(value);
}
