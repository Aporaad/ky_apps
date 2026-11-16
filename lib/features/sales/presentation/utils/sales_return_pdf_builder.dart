import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/utils/report_pdf_arabic.dart';
import '../../../../core/utils/report_pdf_fonts.dart';
import '../../../../core/utils/report_pdf_letterhead.dart';
import '../../../../core/utils/report_pdf_page.dart';
import '../../data/models/sales_parse.dart';
import '../../data/models/sales_return_model.dart';

/// يبني PDF مردود مبيعات رسمي: ترويسة + كتلة المردود/العميل + جدول الأصنode + المجاميع + تواقيع.
/// Builds a formal sales-return PDF: letterhead, the return/customer block, the items table,
/// the totals and signatures — the same unified layout as the invoice.
Future<Uint8List> buildSalesReturnPdf({
  required ReportLetterheadInfo letterhead,
  required SalesReturnDetail detail,
  String? printedBy,
}) async {
  final theme = await ReportPdfFonts.theme();
  final doc = pw.Document(theme: theme);
  final logo = await loadPdfLetterheadLogo(height: 46);
  final title = 'مردود مبيعات رقم ${detail.referenceLabel}';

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
        metaSection: pw.Text(
          pdfArabic(
            'تاريخ المردود: ${detail.date ?? '—'}'
            '${detail.billNo != null ? '   |   الفاتورة الأصلية: ${detail.originLabel}' : ''}',
          ),
          style: const pw.TextStyle(fontSize: 9),
          textDirection: kPdfShapedTextDirection,
        ),
      ),
      footer: (context) => buildReportPdfFooter(context, currency: detail.currencyLabel),
      build: (context) => [
        _infoBlock(detail, printedBy),
        pw.SizedBox(height: 10),
        _itemsTable(detail),
        pw.SizedBox(height: 8),
        _totalsBlock(detail),
        pw.SizedBox(height: 12),
        pdfSignatures(),
      ],
    ),
  );

  return doc.save();
}

pw.Widget _infoBlock(SalesReturnDetail detail, String? printedBy) {
  return pw.Container(
    padding: const pw.EdgeInsets.all(8),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: ReportPdfColors.border, width: 0.5),
      borderRadius: pw.BorderRadius.circular(3),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        _kvRow('رقم المردود', detail.referenceLabel, 'الرقم اليدوي',
            detail.manualReturnNo?.toString() ?? '—'),
        _kvRow('العميل',
            detail.custName.isEmpty ? '—' : detail.custName, 'رقم العميل',
            detail.custNo?.toString() ?? '—'),
        _kvRow('الفاتورة الأصلية', detail.originLabel, 'المستخدم',
            detail.createdByName ?? (printedBy ?? '—')),
        if (detail.note != null) _kvRow('البيان', detail.note!, '', ''),
      ],
    ),
  );
}

pw.Widget _kvRow(String l1, String v1, String l2, String v2) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(flex: 3, child: _kv(l1, v1)),
        pw.SizedBox(width: 8),
        pw.Expanded(flex: 3, child: l2.isEmpty ? pw.SizedBox() : _kv(l2, v2)),
      ],
    ),
  );
}

pw.Widget _kv(String label, String value) {
  return pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Text(
        pdfArabic('$label: '),
        style: const pw.TextStyle(fontSize: 7.5, color: ReportPdfColors.subtleText),
        textDirection: kPdfShapedTextDirection,
      ),
      pw.Expanded(
        child: pw.Text(
          pdfArabic(value),
          style: const pw.TextStyle(fontSize: 8),
          textDirection: kPdfShapedTextDirection,
        ),
      ),
    ],
  );
}

pw.Widget _itemsTable(SalesReturnDetail detail) {
  final rows = <pw.TableRow>[
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBg),
      children: reversedCells([
        pdfTh('م'),
        pdfTh('الصنف'),
        pdfTh('الكمية'),
        pdfTh('السعر'),
        pdfTh('الإجمالي'),
      ]),
    ),
  ];

  for (final line in detail.lines) {
    rows.add(
      pw.TableRow(
        children: reversedCells([
          pdfTd('${line.seq ?? ''}'),
          pdfTd(line.name, align: pw.TextAlign.right),
          pdfTd(line.qtyLabel),
          pdfTd(salesNumber(line.price)),
          pdfTd(line.totalLabel, bold: true),
        ]),
      ),
    );
  }

  return pw.Table(
    border: pw.TableBorder.all(color: ReportPdfColors.border, width: 0.4),
    columnWidths: const {
      0: pw.FlexColumnWidth(0.6),
      1: pw.FlexColumnWidth(4.8),
      2: pw.FlexColumnWidth(1.4),
      3: pw.FlexColumnWidth(1.8),
      4: pw.FlexColumnWidth(2.0),
    },
    children: rows,
  );
}

pw.Widget _totalsBlock(SalesReturnDetail detail) {
  return pw.Container(
    padding: const pw.EdgeInsets.all(8),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: ReportPdfColors.border, width: 0.5),
      borderRadius: pw.BorderRadius.circular(3),
      color: ReportPdfColors.rowStripe,
    ),
    child: pw.Row(
      children: [
        pw.Expanded(child: _money('الإجمالي', detail.total)),
        pw.Expanded(child: _money('الخصم', detail.discount)),
        pw.Expanded(child: _money('صافي المردود', detail.net, highlight: true)),
      ],
    ),
  );
}

pw.Widget _money(String label, double? value, {bool highlight = false}) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 2),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          pdfArabic(label),
          style: const pw.TextStyle(fontSize: 7, color: ReportPdfColors.subtleText),
          textDirection: kPdfShapedTextDirection,
        ),
        pw.Text(
          pdfArabic(value == null ? '—' : salesNumber(value)),
          style: pw.TextStyle(
            fontSize: highlight ? 9 : 8.5,
            fontWeight: pw.FontWeight.bold,
            color: highlight ? ReportPdfColors.accentBlue : PdfColors.black,
          ),
          textDirection: kPdfShapedTextDirection,
        ),
      ],
    ),
  );
}
