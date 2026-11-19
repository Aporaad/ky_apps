import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/utils/report_pdf_fonts.dart';
import '../../../../core/utils/report_pdf_invoice.dart';
import '../../../../core/utils/report_pdf_letterhead.dart';
import '../../../../core/utils/report_pdf_page.dart';
import '../../data/models/purchase_parse.dart';
import '../../data/models/purchase_return_models.dart';

/// يبني PDF مردود مشتريات رسمياً: ترويسة موحّدة + كتلة حقول مقسّمة بلا مربعات
/// (المردود / المورد / المحاسبة) + جدول أصناف + شريط خلاصة بمعادل الريال + التواقيع.
/// Builds a formal purchase-return PDF: the unified letterhead, a box-free field block
/// grouped into return / supplier / accounting sections, an items table, a totals strip
/// with the riyal equivalent, and the signatures — the same shared template as every
/// other document.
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
        metaSection: invoiceMetaRow(
          rightText: purchaseJoin([
            'التاريخ: ${purchaseFormatDate(detail.date)}',
            'النوع: ${detail.typeLabel}',
            'من فاتورة: ${_originLabel(detail)}',
            'أدخلها: ${detail.createdByName ?? '—'}',
          ], separator: '   |   '),
          leftText: printedBy == null ? null : 'طُبعت بواسطة: $printedBy',
        ),
      ),
      footer: (context) => buildReportPdfFooter(context, currency: 'عملة ${detail.curNo}'),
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
        pw.SizedBox(height: 10),
        pdfSignatures(keeper: 'توقيع أمين المخزن'),
      ],
    ),
  );

  return doc.save();
}

/// مرجع الفاتورة الأصلية بصيغة «رقم / سنة» — «—» عند غيابه حتى لا يُطبع «/ —» ناقصاً.
/// The source invoice as «number / year»; a bare dash when absent, never a half reference.
String _originLabel(PurchaseReturnDetail detail) {
  if (detail.billNo == null || detail.billYear == null) return '—';
  return '${detail.billNo} / ${detail.billYear}';
}

/// نص البيان إن وُجد / the note when present, else null.
String? _noteText(PurchaseReturnDetail detail) {
  final note = detail.details?.trim();
  if (note == null || note.isEmpty) return null;
  return note;
}

/// كتلة الحقول: بيانات المردود، المورد والمخزن، ثم المحاسبة والعملة.
/// The field block: return data, supplier & store, then accounting and currency.
pw.Widget _infoBlock(PurchaseReturnDetail detail) {
  return invoiceInfoBlock([
    InvoiceSection('بيانات المردود', [
      InvoiceField.key('رقم المردود', '${detail.returnNo} / ${detail.year}'),
      InvoiceField('الفاتورة الأصلية', _originLabel(detail)),
      InvoiceField('تاريخ المردود', purchaseFormatDate(detail.date)),
      InvoiceField.last('نوع المردود', detail.typeLabel),
    ]),
    InvoiceSection('المورد والمخزن', [
      InvoiceField.key('المورد', detail.provName ?? '—'),
      InvoiceField('رقم المخزن', detail.storeNo?.toString() ?? '—'),
      InvoiceField('أدخلها', detail.createdByName ?? '—'),
      InvoiceField.last('عدد السطور', '${detail.lines.length}'),
    ]),
    InvoiceSection('المحاسبة والعملة', [
      InvoiceField('الحساب المدين', detail.accNo?.toString() ?? '—'),
      InvoiceField('الحساب الدائن', detail.accNo1?.toString() ?? '—'),
      InvoiceField('رقم القيد', detail.entryNo?.toString() ?? '—'),
      InvoiceField.last('الحالة', detail.posted ? 'مرحّلة' : 'غير مرحّلة'),
    ]),
    InvoiceSection('العملة', [
      InvoiceField('عملة المردود', detail.curNo == 1 ? 'ريال يمني' : 'عملة ${detail.curNo}'),
      InvoiceField('سعر الصرف', detail.curNo == 1 ? '—' : purchaseNumber(detail.curPrice)),
      InvoiceField('معادل الصافي', purchaseNumber(detail.netBase)),
    ]),
  ]);
}

/// جدول الأصناف المرتجعة مع سطر الفاتورة الذي رُجع منه.
/// The returned-items table, including the source invoice line each row reverses.
pw.Widget _itemsTable(PurchaseReturnDetail detail) {
  final rows = <pw.TableRow>[
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBg),
      children: reversedCells([
        pdfTh('رقم الصنف'),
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
          pdfTd('${line.sanfNo}', fontSize: 7),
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
      0: pw.FlexColumnWidth(0.7),
      1: pw.FlexColumnWidth(2.9),
      2: pw.FlexColumnWidth(2.7),
      3: pw.FlexColumnWidth(1.1),
      4: pw.FlexColumnWidth(1.2),
      5: pw.FlexColumnWidth(1.5),
      6: pw.FlexColumnWidth(1.2),
    },
    children: rows,
  );
}

/// شريط الخلاصة: الصافي ومعادل الريال مميّزان بخط أساس أزرق — بلا مربعات.
/// The totals strip: net and its riyal equivalent carry a blue baseline rule — no boxes.
pw.Widget _totalsStrip(PurchaseReturnDetail detail) {
  return invoiceTotalsRow([
    InvoiceTotalsItem('الإجمالي', purchaseNumber(detail.total)),
    InvoiceTotalsItem('الخصم', purchaseNumber(detail.discount)),
    InvoiceTotalsItem('الصافي', purchaseNumber(detail.net), highlight: true),
    InvoiceTotalsItem('معادل الريال', purchaseNumber(detail.netBase), highlight: true),
  ]);
}
