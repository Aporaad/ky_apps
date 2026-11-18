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

/// يبني PDF مردود مبيعات رسمي: ترويسة موحّدة + شبكة حقول مرتبة (المردود/العميل/الأصل) +
/// جدول أصناف مخطط + خلاصة مالية بصفوف مع صندوق الصافي + التواقيع — بنفس قالب الفاتورة.
/// Builds a formal sales-return PDF: the unified letterhead, an organized field grid
/// (return/customer/origin), a striped items table, a rowed totals block with a highlighted
/// net box, and the signatures — the same layout as the invoice.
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
        _infoBlock(detail),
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

/// كتلة الحقول المنظمة: كل سطر حقلان (تسمية فوق قيمة) بخط فاصل خفيف، والبيان ممتد.
/// The organized field block: two labelled fields per line with a light rule, and the
/// note spanning the whole width.
pw.Widget _infoBlock(SalesReturnDetail detail) {
  return pw.Container(
    padding: const pw.EdgeInsets.all(8),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: ReportPdfColors.border, width: 0.5),
      borderRadius: pw.BorderRadius.circular(3),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        _tripletRow(
          _field('رقم المردود', detail.referenceLabel, bold: true),
          _field('التاريخ', detail.date ?? '—'),
          _field('نوع المردود', detail.billTypeLabel ?? '—'),
        ),
        _rule(),
        _tripletRow(
          _field('اسم العميل', detail.custName.isEmpty ? 'عميل نقدي' : detail.custName, bold: true),
          _field('الحساب المالي', detail.custNo?.toString() ?? '—'),
          _field('الفاتورة الأصلية', detail.originLabel),
        ),
        _rule(),
        _tripletRow(
          _field('الرقم اليدوي', detail.manualReturnNo?.toString() ?? '—'),
          _field('العملة', detail.currencyLabel),
          _field('الفرع / المخزن', detail.branchNo != null ? 'فرع ${detail.branchNo}' : (detail.storeNo != null ? 'مخزن ${detail.storeNo}' : '—')),
        ),
        if (detail.note != null && detail.note!.trim().isNotEmpty) ...[
          _rule(),
          _field('البيان', detail.note!, span: true),
        ],
      ],
    ),
  );
}

/// خط فاصل أفقي رفيع بين أسطر الحقول / a light rule between the field lines.
pw.Widget _rule() => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
      child: pw.Divider(height: 0.4, thickness: 0.3, color: ReportPdfColors.border),
    );

/// ثلاثة حقول في سطر واحد / three fields in one line.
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

/// حقل واحد: تسمية صغيرة باهتة فوق قيمة واضحة.
/// One field: a small muted caption above a clear value.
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

/// جدول الأصناف المرتجعة: ترويسة ملونة وأسطر مخططة بالتبادل.
/// The returned-items table: a colored header and alternating row stripes.
pw.Widget _itemsTable(SalesReturnDetail detail) {
  final rows = <pw.TableRow>[
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBg),
      children: reversedCells([
        pdfTh('رقم الصنف'),
        pdfTh('الصنف'),
        pdfTh('الكمية'),
        pdfTh('السعر'),
        pdfTh('الإجمالي'),
      ]),
    ),
  ];

  for (var i = 0; i < detail.lines.length; i++) {
    final line = detail.lines[i];
    rows.add(
      pw.TableRow(
        decoration: pw.BoxDecoration(
          color: i.isOdd ? ReportPdfColors.rowStripe : null,
        ),
        children: reversedCells([
          pdfTd('${line.sanfNo ?? line.seq ?? ''}'),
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
      0: pw.FlexColumnWidth(0.9),
      1: pw.FlexColumnWidth(4.5),
      2: pw.FlexColumnWidth(1.4),
      3: pw.FlexColumnWidth(1.8),
      4: pw.FlexColumnWidth(2.0),
    },
    children: rows,
  );
}

/// الخلاصة المالية: جميع حقول الخلاصة في صف وسطر واحد مع إبراز الصافي.
/// The financial totals: all summary fields in a single horizontal row with the net highlighted.
pw.Widget _totalsBlock(SalesReturnDetail detail) {
  pw.Widget item(String label, double? value, {bool highlight = false}) {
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
            pdfArabic(value == null ? '—' : salesNumber(value)),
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
        pw.Expanded(child: item('صافي المردود', detail.net, highlight: true)),
      ],
    ),
  );
}
