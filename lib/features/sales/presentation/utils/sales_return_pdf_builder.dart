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

/// يبني PDF مردود مبيعات رسمي: ترويسة موحّدة + كتلة حقول مقسّمة بلا مربعات
/// (المردود / العميل / السداد) + جدول أصناف مخطط + شريط خلاصة + التواقيع.
/// Builds a formal sales-return PDF: the unified letterhead, a box-free field block grouped
/// into return / customer / payment sections, a striped items table, a hairline totals
/// strip and the signatures — the same shared template as the sales invoice.
///
/// ── رقم الفاتورة الأصلية حقل أساسي: مردود بلا مرجعه لا يُدقَّق، لذا يُطبع في شريط
///    التعريف وأسفل شبكة الحقول معاً.
/// ── The source invoice is a primary field: a return without its reference cannot be
///    audited, so it prints both in the identity strip and in the field block.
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
        metaSection: invoiceMetaRow(
          rightText: salesJoin([
            'التاريخ: ${_dateText(detail.date)}',
            if (detail.billTypeLabel != null) 'النوع: ${detail.billTypeLabel}',
            if (detail.billNo != null) 'الفاتورة الأصلية: ${detail.originLabel}',
            if (detail.branchNo != null) 'فرع ${detail.branchNo}',
          ], separator: '   |   '),
          leftText: printedBy == null ? null : 'طُبعت بواسطة: $printedBy',
        ),
      ),
      footer: (context) => buildReportPdfFooter(context, currency: detail.currencyLabel),
      build: (context) => [
        _infoBlock(detail),
        pw.SizedBox(height: 8),
        _itemsTable(detail),
        if (_noteText(detail) != null) ...[
          pw.SizedBox(height: 6),
          invoiceInfoBlock([
            InvoiceSection('البيان', [InvoiceField.note('ملاحظات المردود', _noteText(detail)!)]),
          ]),
        ],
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

/// كتلة الحقول: بيانات المردود (مع أصله)، العميل، ثم السداد والعملة.
/// The field block: return data (with its origin), the customer, then payment and currency.
pw.Widget _infoBlock(SalesReturnDetail detail) {
  return invoiceInfoBlock([
    InvoiceSection('بيانات المردود', [
      InvoiceField.key('رقم المردود', detail.referenceLabel),
      InvoiceField('الرقم اليدوي', detail.manualReturnNo?.toString() ?? '—'),
      InvoiceField('تاريخ المردود', _dateText(detail.date)),
      InvoiceField.last('نوع المردود', detail.billTypeLabel ?? '—'),
      InvoiceField('الفاتورة الأصلية', detail.originLabel),
      InvoiceField('العملة', detail.currencyLabel),
      InvoiceField.last('عدد السطور', '${detail.itemsCount}'),
    ]),
    InvoiceSection('بيانات العميل', [
      InvoiceField.key(
        'اسم العميل',
        detail.custName.isEmpty ? 'عميل نقدي' : detail.custName,
      ),
      InvoiceField('الحساب المالي', detail.custNo?.toString() ?? '—'),
      InvoiceField('الفرع', detail.branchNo?.toString() ?? '—'),
      InvoiceField.last('المخزن', detail.storeNo?.toString() ?? '—'),
    ]),
  ]);
}

/// جدول الأصناف المرتجعة: ترويسة ملونة وأسطر مخططة بالتبادل.
/// The returned-items table: a colored header and alternating stripes.
pw.Widget _itemsTable(SalesReturnDetail detail) {
  final rows = <pw.TableRow>[
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBg),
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
    columnWidths: const {
      0: pw.FlexColumnWidth(0.8),
      1: pw.FlexColumnWidth(4.6),
      2: pw.FlexColumnWidth(1.4),
      3: pw.FlexColumnWidth(1.8),
      4: pw.FlexColumnWidth(2.0),
    },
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
