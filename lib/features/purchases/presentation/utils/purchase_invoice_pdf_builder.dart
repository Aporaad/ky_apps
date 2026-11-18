import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/utils/report_pdf_arabic.dart';
import '../../../../core/utils/report_pdf_fonts.dart';
import '../../../../core/utils/report_pdf_letterhead.dart';
import '../../../../core/utils/report_pdf_page.dart';
import '../../data/models/purchase_invoice_models.dart';
import '../../data/models/purchase_parse.dart';

/// يبني PDF فاتورة مشتريات رسمية: ترويسة موحّدة + شبكة حقول (الفاتورة/المورد/المخزن) +
/// جدول أصناف مخطط + خلاصة مالية بمعادل الريال + التواقيع.
/// Builds a formal purchase-invoice PDF: the unified letterhead, a field grid
/// (invoice/supplier/store), a striped items table, a totals row with the riyal equivalent,
/// and the signatures.
///
/// ── معادل الريال يُطبع دائماً في عمود مستقل: مبالغ الفاتورة بعملة حساب المورد، وجمعها
///    بلا معادل يعطي رقماً لا معنى له.
/// ── The riyal equivalent always prints in its own column: the amounts are in the supplier's
///    currency, and summing them without the equivalent produces a meaningless figure.
Future<Uint8List> buildPurchaseInvoicePdf({
  required ReportLetterheadInfo letterhead,
  required PurchaseInvoiceDetail detail,
  String? printedBy,
}) async {
  final theme = await ReportPdfFonts.theme();
  final doc = pw.Document(theme: theme);
  final logo = await loadPdfLetterheadLogo(height: 46);
  final title = 'فاتورة مشتريات رقم ${detail.billNo} / ${detail.year}';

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
      footer: (context) => buildReportPdfFooter(context, currency: 'عملة ${detail.curNo1}'),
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

/// سطر التعريف أسفل الترويسة: التاريخ والنوع والفرع ومن طبعها.
/// The identity line under the header: date, type, branch and the printer.
pw.Widget _metaRow(PurchaseInvoiceDetail detail, String? printedBy) {
  return pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      pw.Text(
        pdfArabic([
          'التاريخ: ${purchaseFormatDate(detail.date)}',
          'النوع: ${detail.typeLabel}',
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
  );
}

/// كتلة الحقول: ثلاثة في السطر لتقليل الارتفاع، والبيان يمتد على السطر كاملاً.
/// The field block: three per line to keep the sheet short; the note spans the full width.
pw.Widget _infoBlock(PurchaseInvoiceDetail detail) {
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
          _field('رقم الفاتورة', '${detail.billNo} / ${detail.year}', bold: true),
          _field('الرقم اليدوي', detail.manualBillNo?.toString() ?? '—'),
          _field('فاتورة المورد', detail.provBill ?? '—'),
        ),
        _rule(),
        _tripletRow(
          _field('المورد', detail.provName ?? '—', bold: true),
          _field('المخزن', detail.storeName ?? '—'),
          _field('نوع السداد', detail.typeLabel),
        ),
        _rule(),
        _tripletRow(
          _field('الحساب المدين', detail.accName ?? detail.accNo?.toString() ?? '—'),
          _field('الحساب الدائن', detail.accName1 ?? detail.accNo1?.toString() ?? '—'),
          _field(
            'العملة',
            detail.curNo1 == 1 ? 'ريال يمني' : 'عملة ${detail.curNo1} · سعر ${purchaseNumber(detail.curPrice1)}',
          ),
        ),
        _rule(),
        _tripletRow(
          _field('رقم القيد', detail.entryNo?.toString() ?? 'غير مرحّلة'),
          _field('الحالة', detail.posted ? 'مرحّلة' : 'غير مرحّلة'),
          _field('عدد السطور', detail.lines.length.toString()),
        ),
        if (detail.details != null && detail.details!.trim().isNotEmpty) ...[
          _rule(),
          _field('البيان', detail.details!, span: true),
        ],
        if (!detail.storeIsStock) ...[
          _rule(),
          _field('تنبيه', 'مخزن مستثنى من أرصدة المخزون (مخزن قديم) — القيد المحاسبي قائم دون أثر مخزني.', span: true),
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

/// جدول الأصناف: عمود للمعادل بالريال بجانب الإجمالي بعملة الفاتورة.
/// The items table: a riyal-equivalent column beside the invoice-currency total.
pw.Widget _itemsTable(PurchaseInvoiceDetail detail) {
  final rows = <pw.TableRow>[
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBg),
      children: reversedCells([
        pdfTh('الصنف'),
        pdfTh('الصنف الفرعي'),
        pdfTh('الكمية'),
        pdfTh('السعر'),
        pdfTh('الخصم'),
        pdfTh('الإجمالي'),
        pdfTh('المعادل'),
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
          pdfTd(purchaseNumber(line.discount)),
          pdfTd(purchaseNumber(line.total), bold: true),
          pdfTd(purchaseNumber(line.stkTot), fontSize: 7.5),
        ]),
      ),
    );
  }

  return pw.Table(
    border: pw.TableBorder.all(color: ReportPdfColors.border, width: 0.4),
    columnWidths: const {
      0: pw.FlexColumnWidth(3.0),
      1: pw.FlexColumnWidth(2.6),
      2: pw.FlexColumnWidth(1.1),
      3: pw.FlexColumnWidth(1.2),
      4: pw.FlexColumnWidth(1.0),
      5: pw.FlexColumnWidth(1.4),
      6: pw.FlexColumnWidth(1.4),
    },
    children: rows,
  );
}

/// الخلاصة المالية في صف واحد مع إبراز الصافي والمعادل.
/// The totals in one row with the net and the riyal equivalent highlighted.
pw.Widget _totalsBlock(PurchaseInvoiceDetail detail) {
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
