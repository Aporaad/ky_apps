import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/utils/report_pdf_arabic.dart';
import '../../../../core/utils/report_pdf_fonts.dart';
import '../../../../core/utils/report_pdf_letterhead.dart';
import '../../../../core/utils/report_pdf_page.dart';
import '../../data/models/purchase_parse.dart';
import '../../data/models/purchase_return_models.dart';

/// يبني PDF مردود مشتريات رسمياً — نفس ترويسة وتذييل بقية المستندات.
/// Builds a formal purchase-return PDF — the same letterhead and footer as every document.
///
/// ── رقم الفاتورة الأصلية يُطبع بجانب رقم المردود دائماً: مردود بلا مرجعه لا يُدقَّق.
/// ── The source invoice number always prints beside the return number: a return without its
///    reference cannot be audited.
Future<Uint8List> buildPurchaseReturnPdf({
  required ReportLetterheadInfo letterhead,
  required PurchaseReturnDetail detail,
  String? printedBy,
}) async {
  final theme = await ReportPdfFonts.theme();
  final doc = pw.Document(theme: theme);
  final logo = await loadPdfLetterheadLogo(height: 46);
  final title = 'مردود مشتريات رقم ${detail.returnNo} / ${detail.year}';

  doc.addPage(
    pw.MultiPage(
      maxPages: kReportPdfMaxPages,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
      textDirection: pw.TextDirection.rtl,
      header: (context) => buildReportPdfHeader(
        letterhead: letterhead,
        title: title,
        logo: logo,
        metaSection: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              pdfArabic([
                'التاريخ: ${purchaseFormatDate(detail.date)}',
                'النوع: ${detail.typeLabel}',
                'من فاتورة: ${detail.billNo ?? '—'} / ${detail.billYear ?? '—'}',
              ].join('   |   ')),
              style: const pw.TextStyle(fontSize: 9),
              textDirection: kPdfShapedTextDirection,
            ),
            pw.Text(
              pdfArabic(printedBy == null ? '' : 'طُبعت بواسطة: $printedBy'),
              style: const pw.TextStyle(fontSize: 9, color: ReportPdfColors.subtleText),
              textDirection: kPdfShapedTextDirection,
            ),
          ],
        ),
      ),
      footer: (context) => buildReportPdfFooter(context, currency: 'عملة ${detail.curNo}'),
      build: (context) => [
        _infoBlock(detail),
        pw.SizedBox(height: 8),
        _itemsTable(detail),
        pw.SizedBox(height: 6),
        _totalsBlock(detail),
        pw.SizedBox(height: 10),
        pdfSignatures(keeper: 'توقيع أمين المخزن'),
      ],
    ),
  );

  return doc.save();
}

pw.Widget _infoBlock(PurchaseReturnDetail detail) {
  return pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: ReportPdfColors.border, width: 0.5),
      borderRadius: pw.BorderRadius.circular(3),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        _tripletRow(
          _field('رقم المردود', '${detail.returnNo} / ${detail.year}', bold: true),
          _field('الفاتورة الأصلية', '${detail.billNo ?? '—'} / ${detail.billYear ?? '—'}'),
          _field('نوع السداد', detail.typeLabel),
        ),
        _rule(),
        _tripletRow(
          _field('المورد', detail.provName ?? '—', bold: true),
          _field('رقم القيد', detail.entryNo?.toString() ?? 'غير مرحّلة'),
          _field('الحالة', detail.posted ? 'مرحّلة' : 'غير مرحّلة'),
        ),
        _rule(),
        _tripletRow(
          _field('عملة المردود', detail.curNo == 1 ? 'ريال يمني' : 'عملة ${detail.curNo}'),
          _field('سعر الصرف', purchaseNumber(detail.curPrice)),
          _field('عدد السطور', detail.lines.length.toString()),
        ),
        if (detail.details != null && detail.details!.trim().isNotEmpty) ...[
          _rule(),
          _field('البيان', detail.details!, span: true),
        ],
      ],
    ),
  );
}

pw.Widget _rule() => pw.Padding(
  padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
  child: pw.Divider(height: 0.4, thickness: 0.3, color: ReportPdfColors.border),
);

pw.Widget _tripletRow(pw.Widget c1, pw.Widget c2, pw.Widget c3) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 1),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(child: c1),
        pw.SizedBox(width: 8),
        pw.Expanded(child: c2),
        pw.SizedBox(width: 8),
        pw.Expanded(child: c3),
      ],
    ),
  );
}

pw.Widget _field(String label, String value, {bool bold = false, bool span = false}) {
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    mainAxisSize: pw.MainAxisSize.min,
    children: [
      pw.Text(
        pdfArabic(label),
        style: const pw.TextStyle(fontSize: 6.5, color: ReportPdfColors.subtleText),
        textDirection: kPdfShapedTextDirection,
      ),
      pw.SizedBox(height: 1),
      pw.Text(
        pdfArabic(value.isEmpty ? '—' : value),
        maxLines: span ? 3 : 1,
        style: pw.TextStyle(
          fontSize: bold ? 9 : 8,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
        textDirection: kPdfShapedTextDirection,
      ),
    ],
  );
}

pw.Widget _itemsTable(PurchaseReturnDetail detail) {
  final rows = <pw.TableRow>[
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBg),
      children: reversedCells([
        pdfTh('الصنف'),
        pdfTh('الصنف الفرعي'),
        pdfTh('الكمية'),
        pdfTh('السعر'),
        pdfTh('الإجمالي'),
        pdfTh('سطر الفاتورة'),
      ]),
    ),
  ];

  for (var i = 0; i < detail.lines.length; i++) {
    final line = detail.lines[i];

    rows.add(
      pw.TableRow(
        decoration: pw.BoxDecoration(color: i.isOdd ? ReportPdfColors.rowStripe : null),
        children: reversedCells([
          pdfTd(line.sanfName ?? '—', align: pw.TextAlign.right),
          pdfTd(line.subName ?? '—', align: pw.TextAlign.right, fontSize: 7),
          pdfTd(purchaseNumber(line.qty)),
          pdfTd(purchaseNumber(line.price)),
          pdfTd(purchaseNumber(line.total), bold: true),
          pdfTd(line.seqSales?.toString() ?? '—', fontSize: 7),
        ]),
      ),
    );
  }

  return pw.Table(
    border: pw.TableBorder.all(color: ReportPdfColors.border, width: 0.4),
    columnWidths: const {
      0: pw.FlexColumnWidth(3.1),
      1: pw.FlexColumnWidth(2.9),
      2: pw.FlexColumnWidth(1.1),
      3: pw.FlexColumnWidth(1.2),
      4: pw.FlexColumnWidth(1.5),
      5: pw.FlexColumnWidth(1.2),
    },
    children: rows,
  );
}

pw.Widget _totalsBlock(PurchaseReturnDetail detail) {
  pw.Widget item(String label, double value, {bool highlight = false}) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: highlight
          ? pw.BoxDecoration(
              border: pw.Border.all(color: ReportPdfColors.accentBlue, width: 0.8),
              borderRadius: pw.BorderRadius.circular(3),
              color: PdfColors.white,
            )
          : null,
      child: pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Text(
            pdfArabic(label),
            style: pw.TextStyle(
              fontSize: 7,
              fontWeight: highlight ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: highlight ? ReportPdfColors.accentBlue : ReportPdfColors.subtleText,
            ),
            textDirection: kPdfShapedTextDirection,
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            pdfArabic(purchaseNumber(value)),
            style: pw.TextStyle(
              fontSize: highlight ? 10 : 8.5,
              fontWeight: pw.FontWeight.bold,
              color: highlight ? ReportPdfColors.accentBlue : PdfColors.black,
            ),
            textDirection: kPdfShapedTextDirection,
          ),
        ],
      ),
    );
  }

  return pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: ReportPdfColors.border, width: 0.5),
      borderRadius: pw.BorderRadius.circular(3),
      color: ReportPdfColors.rowStripe,
    ),
    child: pw.Row(
      children: [
        pw.Expanded(child: item('الإجمالي', detail.total)),
        pw.Container(width: 0.5, height: 22, color: ReportPdfColors.border),
        pw.Expanded(child: item('الخصم', detail.discount)),
        pw.Container(width: 0.5, height: 22, color: ReportPdfColors.border),
        pw.Expanded(child: item('الصافي', detail.net, highlight: true)),
        pw.Container(width: 0.5, height: 22, color: ReportPdfColors.border),
        pw.Expanded(child: item('معادل الريال', detail.netBase, highlight: true)),
      ],
    ),
  );
}
