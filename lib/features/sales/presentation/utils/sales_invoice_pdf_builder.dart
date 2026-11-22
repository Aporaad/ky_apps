import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/utils/report_pdf_fonts.dart';
import '../../../../core/utils/report_pdf_invoice.dart';
import '../../../../core/utils/report_pdf_letterhead.dart';
import '../../../../core/utils/report_pdf_page.dart';
import '../../data/models/sales_invoice_detail_model.dart';
import '../../data/models/sales_parse.dart';

/// يبني PDF فاتورة مبيعات رسمية: ترويسة موحّدة + كتلة حقول بلا مربعات + جدول أصناف +
/// شريط خلاصة + التواقيع.
/// Builds a formal sales-invoice PDF: the unified letterhead, a box-free field block, a
/// striped items table, a hairline totals strip and the signatures.
///
/// ── رقم الفاتورة في العنوان، والتاريخ والنوع في شريط التعريف أعلى الصفحة — فلا يُعادان
///    داخل شبكة الحقول. الفرع وعدد السطور محذوفان، والبيان داخل «تفاصيل الفاتورة».
/// ── The bill number is in the title and the date/type in the top identity strip, so the
///    field grid never repeats them. Branch and line-count are dropped; the note lives inside
///    the invoice-details section, not as its own group.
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
  final logo = await loadPdfLetterheadLogo(height: 64);
  final title = 'فاتورة مبيعات رقم ${detail.titleLabel}';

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
        metaSection: invoiceMetaRow(
          rightText: salesJoin([
            'التاريخ: ${_dateText(detail.date)}',
            if (detail.billTypeLabel != null) 'النوع: ${detail.billTypeLabel}',
          ], separator: '   |   '),
          // «طُبعت بواسطة» في التذييل الرسمي وحده — لا تكرار في الشريط العلوي.
          // «Printed by» lives in the official footer only — never duplicated in the top strip.
        ),
      ),
      // العملة مذكورة في قسم التفاصيل، فلا تتكرر في تذييل الورقة.
      // The currency is already in the details section — never repeated in the page footer.
      footer: (context) => buildReportPdfFooter(context),
      build: (context) => [
        _infoBlock(detail),
        pw.SizedBox(height: 8),
        _itemsTable(detail),
        pw.SizedBox(height: 6),
        _totalsStrip(detail),
        pw.SizedBox(height: 12),
        pdfSignatures(),
      ],
    ),
  );

  return doc.save();
}

/// نص البيان إن وُجد، وإلا `null` — يُدرَج داخل تفاصيل الفاتورة لا كقسم مستقل.
/// The note when present, else null — rendered inside the invoice-details section, not a
/// standalone group.
String? _noteText(SalesInvoiceDetail detail) {
  final note = detail.note?.trim();
  if (note == null || note.isEmpty) return null;
  return note;
}

/// التاريخ بصيغة يوم/شهر/سنة — نص أوراكل الخام قد يصل ISO أو منسوكاً بالفعل.
/// Dates print as DD/MM/YYYY; the raw Oracle text may arrive ISO or already formatted.
String _dateText(String? raw) {
  final value = raw?.trim();
  if (value == null || value.isEmpty) return '—';
  final parsed = DateTime.tryParse(value);
  return parsed == null ? value : salesFormatDate(parsed);
}

/// كتلة الحقول: بقية تفاصيل الفاتورة أولاً، ثم «البيان» و«أدخلها» في سطر أخير واحد.
/// The field block: the rest of the invoice details first, then «البيان» and «أدخلها» in one
/// final row — exactly where the clerk reads them, never at the top.
pw.Widget _infoBlock(SalesInvoiceDetail detail) {
  final note = _noteText(detail);
  final cash = detail.billType == 1;
  return invoiceInfoBlock([
    InvoiceSection('تفاصيل الفاتورة', [
      InvoiceField('الرقم اليدوي', detail.manualBillNo?.toString() ?? '—'),
      // «طريقة الدفع» تُطبع دائماً: النص المخزَّن، أو صندوق/حوالة في الفاتورة النقدية.
      // The payment method always prints: the stored text, or cash box/transfer for cash.
      InvoiceField('طريقة الدفع', detail.paymentLabel),
      InvoiceField('العملة', detail.currencyLabel),
      InvoiceField('حالة السداد', detail.paymentStatus?.label ?? '—'),
      // السطر الأخير: «البيان» عرضاً و«أدخلها» بعده في السطر نفسه.
      // Last row: the note wide, the entering user beside it on the very same line.
      if (note != null) InvoiceField('البيان', note, flex: 3, startLine: true),
      InvoiceField.last('أدخلها', detail.createdByName ?? '—', flex: note != null ? 1 : 4),
    ]),
    // النقدي: الحساب المالي وحده — لا اسم «مبيعات نقدية» ولا صف عميل وهمي.
    // Cash: the financial account alone — no placeholder customer line.
    InvoiceSection(cash ? 'بيانات الدفع' : 'بيانات العميل', [
      if (!cash)
        InvoiceField.key(
          'اسم العميل',
          detail.custName.isEmpty ? 'عميل غير مسمّى' : detail.custName,
        ),
      InvoiceField('الحساب المالي', detail.accountLabel),
    ]),
  ]);
}

/// جدول الأصناف: ترويسة ملونة وأسطر مخططة بالتبادل لسهولة القراءة الأفقية.
/// The items table: a colored header and alternating stripes for horizontal reading.
pw.Widget _itemsTable(SalesInvoiceDetail detail) {
  final rows = <pw.TableRow>[
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBgSoft),
      children: reversedCells([
        pdfTh('#'),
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
          pdfTd('${line.sanfNo ?? line.seq ?? ''}', fontSize: 7),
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
    // العروض تُعكس مع الخلايا: «#» ضيّق دائماً و«الصنف» الأوسع.
    // Widths reverse with the cells: «#» is always narrow and «الصنف» the widest.
    columnWidths: reversedColumnWidths(const [
      pw.FlexColumnWidth(0.8),
      pw.FlexColumnWidth(4.2),
      pw.FlexColumnWidth(1.2),
      pw.FlexColumnWidth(1.6),
      pw.FlexColumnWidth(1.4),
      pw.FlexColumnWidth(1.8),
    ]),
    children: rows,
  );
}

/// شريط الخلاصة في سطر واحد: الصافي والمتبقي مميّزان بخط أساس أزرق بلا مربعات.
/// The totals in a single line: net and remaining carry a blue baseline rule, no boxes.
pw.Widget _totalsStrip(SalesInvoiceDetail detail) {
  return invoiceTotalsRow([
    InvoiceTotalsItem('الإجمالي', salesNumber(detail.total)),
    InvoiceTotalsItem('الخصم', salesNumber(detail.discount)),
    InvoiceTotalsItem('الصافي', salesNumber(detail.net), highlight: true),
    InvoiceTotalsItem('المدفوع', salesNumber(detail.amountPaid)),
    InvoiceTotalsItem(
      'المتبقي',
      salesNumber(detail.remaining),
      highlight: (detail.remaining ?? 0) > 0,
    ),
  ]);
}
