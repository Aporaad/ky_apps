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

/// كتلة الحقول المنظمة: كل سطر حقلان (تسمية فوق قيمة) بخط فاصل خفيف، والبيان ممتد.
/// The organized field block: two labelled fields per line with a light rule, and the
/// note spanning the whole width.
pw.Widget _infoBlock(SalesInvoiceDetail detail) {
  return pw.Container(
    padding: const pw.EdgeInsets.all(8),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: ReportPdfColors.border, width: 0.5),
      borderRadius: pw.BorderRadius.circular(3),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        _fieldRow(
          _field('رقم الفاتورة', detail.referenceLabel, bold: true),
          _field('الرقم اليدوي', detail.manualBillNo?.toString() ?? '—'),
        ),
        _rule(),
        _fieldRow(
          _field('التاريخ', detail.date ?? '—'),
          _field('نوع الفاتورة', detail.billTypeLabel ?? '—'),
        ),
        _rule(),
        _fieldRow(
          _field('العميل', detail.custName.isEmpty ? '—' : detail.custName, bold: true),
          _field('رقم العميل', detail.custNo?.toString() ?? '—'),
        ),
        _rule(),
        _fieldRow(
          _field('الهاتف', detail.telNo1 ?? '—'),
          _field('نوع السداد', detail.paymentMethod ?? '—'),
        ),
        _rule(),
        _fieldRow(
          _field('العنوان', detail.address ?? '—'),
          _field('المستفيد', detail.beneficiaryName ?? '—'),
        ),
        if (detail.note != null) ...[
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

/// زوج حقول في سطر واحد / one line holding two fields.
pw.Widget _fieldRow(pw.Widget right, pw.Widget left) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 1),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(child: right),
        pw.SizedBox(width: 10),
        pw.Expanded(child: left),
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
        pdfTh('م'),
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
          pdfTd('${line.seq ?? ''}'),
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
      0: pw.FlexColumnWidth(0.6),
      1: pw.FlexColumnWidth(4.4),
      2: pw.FlexColumnWidth(1.2),
      3: pw.FlexColumnWidth(1.6),
      4: pw.FlexColumnWidth(1.4),
      5: pw.FlexColumnWidth(1.8),
    },
    children: rows,
  );
}

/// الخلاصة المالية: صفوف مرتبة يميناً وصندوق مميز للصافي يساراً.
/// The financial summary: tidy rows on the right and a highlighted net box on the left.
pw.Widget _totalsBlock(SalesInvoiceDetail detail) {
  return pw.Container(
    padding: const pw.EdgeInsets.all(8),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: ReportPdfColors.border, width: 0.5),
      borderRadius: pw.BorderRadius.circular(3),
      color: ReportPdfColors.rowStripe,
    ),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _totalRow('الإجمالي', detail.total),
              _rule(),
              _totalRow('الخصم', detail.discount),
              _rule(),
              _totalRow('المدفوع', detail.amountPaid),
              _rule(),
              _totalRow('المتبقي', detail.remaining),
            ],
          ),
        ),
        pw.SizedBox(width: 10),
        pw.Container(
          width: 120,
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: ReportPdfColors.accentBlue, width: 0.8),
            borderRadius: pw.BorderRadius.circular(3),
            color: PdfColors.white,
          ),
          child: pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Text(
                pdfArabic('الصافي'),
                style: const pw.TextStyle(
                  fontSize: 7.5,
                  color: ReportPdfColors.subtleText,
                ),
                textDirection: kPdfShapedTextDirection,
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                pdfArabic(detail.net == null ? '—' : salesNumber(detail.net)),
                style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                  color: ReportPdfColors.accentBlue,
                ),
                textDirection: kPdfShapedTextDirection,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// صف قيمة مالية: التسمية يميناً والقيمة عريضة يساراً.
/// A money row: the label on the right, a bold value on the left.
pw.Widget _totalRow(String label, double? value) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 1),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          pdfArabic(label),
          style: const pw.TextStyle(fontSize: 7.5, color: ReportPdfColors.subtleText),
          textDirection: kPdfShapedTextDirection,
        ),
        pw.Text(
          pdfArabic(value == null ? '—' : salesNumber(value)),
          style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
          textDirection: kPdfShapedTextDirection,
        ),
      ],
    ),
  );
}
