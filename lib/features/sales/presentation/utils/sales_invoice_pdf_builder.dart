import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/utils/report_pdf_arabic.dart';
import '../../../../core/utils/report_pdf_fonts.dart';
import '../../../../core/utils/report_pdf_letterhead.dart';
import '../../../../core/utils/report_pdf_page.dart';
import '../../data/models/sales_invoice_detail_model.dart';
import '../../data/models/sales_parse.dart';

/// يبني PDF فاتورة مبيعات رسمية: ترويسة موحّدة + شبكة حقول مرتبة (الفاتورة/العميل/السداد) +
/// جدول أصناف مخطط + خلاصة مالية بصفوف مع صندوق الصافي + التواقيع.
/// Builds a formal sales-invoice PDF: the unified letterhead, an organized field grid
/// (invoice/customer/payment), a striped items table, a rowed totals block with a highlighted
/// net box, and the signatures — matching the app's other statements.
///
/// «المتبقي» يُحسب NET − AMOUNT_PAID ولا يُعرض NET كرصيد أبداً.
/// Remaining is NET − AMOUNT_PAID; NET is never printed as a balance.
Future<Uint8List> buildSalesInvoicePdf({
  required ReportLetterheadInfo letterhead,
  required SalesInvoiceDetail detail,
  String? printedBy,
}) async {
  final theme = await ReportPdfFonts.theme();
  final doc = pw.Document(theme: theme);
  final logo = await loadPdfLetterheadLogo(height: 46);
  final title = 'فاتورة مبيعات رقم ${detail.referenceLabel}';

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
        metaSection: _metaRow(detail, printedBy),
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

/// سطر التعريف أسفل الترويسة: التاريخ + نوع الفاتورة + الفرع + من طبعها.
/// The identity line under the header: date, bill type, branch and the printer.
pw.Widget _metaRow(SalesInvoiceDetail detail, String? printedBy) {
  return pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      pw.Text(
        pdfArabic(
          salesJoin([
            'التاريخ: ${detail.date ?? '—'}',
            if (detail.billTypeLabel != null) 'النوع: ${detail.billTypeLabel}',
            if (detail.branchNo != null) 'فرع ${detail.branchNo}',
          ], separator: '   |   '),
        ),
        style: const pw.TextStyle(fontSize: 9),
        textDirection: kPdfShapedTextDirection,
      ),
      pw.Text(
        pdfArabic(
          printedBy == null ? '' : 'طُبعت بواسطة: $printedBy',
        ),
        style: const pw.TextStyle(fontSize: 9, color: ReportPdfColors.subtleText),
        textDirection: kPdfShapedTextDirection,
      ),
    ],
  );
}

/// كتلة الحقول المنظمة: 3 حقول في كل سطر لتقليل مساحة الارتفاع، مع دمج بيانات العميل.
/// The organized field block: three fields per line to reduce height, with customer data merged.
pw.Widget _infoBlock(SalesInvoiceDetail detail) {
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
          _field('رقم الفاتورة', detail.referenceLabel, bold: true),
          _field('التاريخ', detail.date ?? '—'),
          _field('نوع الفاتورة', detail.billTypeLabel ?? '—'),
        ),
        _rule(),
        _tripletRow(
          _field('اسم العميل', detail.custName.isEmpty ? 'عميل نقدي' : detail.custName, bold: true),
          _field('الحساب المالي', detail.custNo?.toString() ?? '—'),
          _field('نوع السداد', detail.paymentMethod ?? '—'),
        ),
        _rule(),
        _tripletRow(
          _field('الرقم اليدوي', detail.manualBillNo?.toString() ?? '—'),
          _field('العملة', detail.currencyLabel),
          _field('الفرع', detail.branchNo != null ? '${detail.branchNo}' : '—'),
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

/// جدول الأصناف: ترويسة ملونة وأسطر مخططة بالتبادل لسهولة القراءة الأفقية.
/// The items table: a colored header and alternating row stripes for horizontal reading.
pw.Widget _itemsTable(SalesInvoiceDetail detail) {
  final rows = <pw.TableRow>[
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBg),
      children: reversedCells([
        pdfTh('رقم الصنف'),
        pdfTh('الصنف'),
        pdfTh('الكمية'),
        pdfTh('السعر'),
        pdfTh('الخصم'),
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
          pdfTd(line.priceLabel),
          pdfTd(salesNumber(line.discount)),
          pdfTd(line.totalLabel, bold: true),
        ]),
      ),
    );
  }

  return pw.Table(
    border: pw.TableBorder.all(color: ReportPdfColors.border, width: 0.4),
    columnWidths: const {
      0: pw.FlexColumnWidth(0.9),
      1: pw.FlexColumnWidth(4.1),
      2: pw.FlexColumnWidth(1.2),
      3: pw.FlexColumnWidth(1.6),
      4: pw.FlexColumnWidth(1.4),
      5: pw.FlexColumnWidth(1.8),
    },
    children: rows,
  );
}

/// الخلاصة المالية: جميع حقول الخلاصة في صف وسطر واحد مع إبراز الصافي.
/// The financial totals: all summary fields in a single horizontal row with the net highlighted.
pw.Widget _totalsBlock(SalesInvoiceDetail detail) {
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
        pw.Expanded(child: item('الصافي', detail.net, highlight: true)),
        pw.Container(width: 0.5, height: 22, color: ReportPdfColors.border),
        pw.Expanded(child: item('المدفوع', detail.amountPaid)),
        pw.Container(width: 0.5, height: 22, color: ReportPdfColors.border),
        pw.Expanded(child: item('المتبقي', detail.remaining, highlight: (detail.remaining ?? 0) > 0)),
      ],
    ),
  );
}
