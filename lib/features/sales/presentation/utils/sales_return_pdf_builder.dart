import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/utils/report_pdf_fonts.dart';
import '../../../../core/utils/report_pdf_invoice.dart';
import '../../../../core/utils/report_pdf_letterhead.dart';
import '../../../../core/utils/report_pdf_page.dart';
import '../../data/models/sales_parse.dart';
import '../../data/models/sales_return_model.dart';

/// يبني PDF مردود مبيعات رسمي: ترويسة موحّدة + كتلة حقول بلا مربعات + جدول أصناف +
/// شريط خلاصة + التواقيع — نفس قالب فاتورة المبيعات.
/// Builds a formal sales-return PDF: the unified letterhead, a box-free field block, a
/// striped items table, a hairline totals strip and the signatures — the sales-invoice
/// template exactly.
///
/// ── رقم المردود في العنوان، والتاريخ والنوع والفاتورة الأصلية في شريط التعريف أعلى
///    الصفحة — فلا تُعاد داخل الشبكة. الفرع ورقم المخزن وعدد السطور محذوفة، والبيان داخل
///    «تفاصيل المردود».
/// ── The return number is in the title and the date/type/origin-bill in the top strip, so the
///    grid never repeats them. Branch, store number and line-count are dropped; the note lives
///    inside the return-details section.
Future<Uint8List> buildSalesReturnPdf({
  required ReportLetterheadInfo letterhead,
  required SalesReturnDetail detail,
  String? printedBy,
}) async {
  final theme = await ReportPdfFonts.theme();
  final doc = pw.Document(theme: theme);
  final logo = await loadPdfLetterheadLogo(height: 64);
  final title = 'مردود مبيعات رقم ${detail.titleLabel}';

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
            if (detail.billNo != null) 'الفاتورة الأصلية: ${detail.originLabel}',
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

/// نص البيان إن وُجد / the note when present, else null.
String? _noteText(SalesReturnDetail detail) {
  final note = detail.note?.trim();
  if (note == null || note.isEmpty) return null;
  return note;
}

/// التاريخ بصيغة يوم/شهر/سنة / dates print as DD/MM/YYYY.
String _dateText(String? raw) {
  final value = raw?.trim();
  if (value == null || value.isEmpty) return '—';
  final parsed = DateTime.tryParse(value);
  return parsed == null ? value : salesFormatDate(parsed);
}

/// كتلة الحقول: بقية التفاصيل أولاً، ثم «البيان» و«أدخلها» في سطر أخير واحد.
/// The field block: the remaining details first, then «البيان» and «أدخلها» in one final row.
pw.Widget _infoBlock(SalesReturnDetail detail) {
  final note = _noteText(detail);
  return invoiceInfoBlock([
    InvoiceSection('تفاصيل المردود', [
      InvoiceField('الرقم اليدوي', detail.manualReturnNo?.toString() ?? '—'),
      InvoiceField('العملة', detail.currencyLabel),
      // السطر الأخير: «البيان» عرضاً و«أدخلها» بعده في السطر نفسه.
      // Last row: the note wide, the entering user beside it on the very same line.
      if (note != null) InvoiceField('البيان', note, flex: 3, startLine: true),
      InvoiceField.last('أدخلها', detail.createdByName ?? '—', flex: note != null ? 1 : 4),
    ]),
    // النقدي: الحساب المالي وحده بدل اسم «مبيعات نقدية» الوهمي.
    // Cash: the financial account alone instead of the placeholder customer name.
    InvoiceSection(detail.billType == 1 ? 'بيانات الدفع' : 'بيانات العميل', [
      if (detail.billType != 1)
        InvoiceField.key(
          'اسم العميل',
          detail.custName.isEmpty ? 'عميل غير مسمّى' : detail.custName,
        ),
      InvoiceField('الحساب المالي', detail.accountLabel),
    ]),
  ]);
}

/// جدول الأصناف المرتجعة: ترويسة ملونة وأسطر مخططة بالتبادل.
/// The returned-items table: a colored header and alternating stripes.
pw.Widget _itemsTable(SalesReturnDetail detail) {
  final rows = <pw.TableRow>[
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBgSoft),
      children: reversedCells([
        pdfTh('#'),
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
          pdfTd('${line.sanfNo ?? line.seq ?? ''}', fontSize: 7),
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
    columnWidths: reversedColumnWidths(const [
      pw.FlexColumnWidth(0.8),
      pw.FlexColumnWidth(4.6),
      pw.FlexColumnWidth(1.4),
      pw.FlexColumnWidth(1.8),
      pw.FlexColumnWidth(2.0),
    ]),
    children: rows,
  );
}

/// شريط الخلاصة: صافي المردود مميّز بخط أساس أزرق — بلا مربعات.
/// The totals strip: the net return carries a blue baseline rule — no boxes.
pw.Widget _totalsStrip(SalesReturnDetail detail) {
  return invoiceTotalsRow([
    InvoiceTotalsItem('الإجمالي', salesNumber(detail.total)),
    InvoiceTotalsItem('الخصم', salesNumber(detail.discount)),
    InvoiceTotalsItem('صافي المردود', salesNumber(detail.net), highlight: true),
  ]);
}
