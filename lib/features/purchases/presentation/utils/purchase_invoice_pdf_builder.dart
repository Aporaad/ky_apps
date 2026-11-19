import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/utils/report_pdf_fonts.dart';
import '../../../../core/utils/report_pdf_invoice.dart';
import '../../../../core/utils/report_pdf_letterhead.dart';
import '../../../../core/utils/report_pdf_page.dart';
import '../../data/models/purchase_invoice_models.dart';
import '../../data/models/purchase_parse.dart';

/// يبني PDF فاتورة مشتريات رسمية: ترويسة موحّدة + كتلة حقول مقسّمة بلا مربعات
/// (الفاتورة / المورد والمخزن / المحاسبة) + جدول أصناف بعمود معادل + شريط خلاصة + التواقيع.
/// Builds a formal purchase-invoice PDF: the unified letterhead, a box-free field block
/// grouped into document / supplier & store / accounting sections, a striped items table
/// with its riyal-equivalent column, a hairline totals strip and the signatures.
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
        metaSection: invoiceMetaRow(
          rightText: purchaseJoin([
            'التاريخ: ${purchaseFormatDate(detail.date)}',
            'النوع: ${detail.typeLabel}',
            'أدخلها: ${detail.createdByName ?? '—'}',
          ], separator: '   |   '),
          leftText: printedBy == null ? null : 'طُبعت بواسطة: $printedBy',
        ),
      ),
      footer: (context) => buildReportPdfFooter(context, currency: 'عملة ${detail.curNo1}'),
      build: (context) => [
        _infoBlock(detail),
        pw.SizedBox(height: 8),
        _itemsTable(detail),
        if (_noteText(detail) != null || !detail.storeIsStock) ...[
          pw.SizedBox(height: 6),
          invoiceInfoBlock(_remarkSections(detail)),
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

/// نص البيان إن وُجد / the note when present, else null.
String? _noteText(PurchaseInvoiceDetail detail) {
  final note = detail.details?.trim();
  if (note == null || note.isEmpty) return null;
  return note;
}

/// أقسام الملاحظات أسفل الجدول: تنبيه المخزن المستثنى ثم البيان — لا يُطبع فارغ منهما.
/// The remark sections under the table: the excluded-store warning, then the note. Neither
/// prints when empty.
List<InvoiceSection> _remarkSections(PurchaseInvoiceDetail detail) {
  return [
    if (!detail.storeIsStock)
      InvoiceSection('تنبيه', [
        InvoiceField.note(
          'أثر مخزني',
          'مخزن مستثنى من أرصدة المخزون (مخزن قديم) — القيد المحاسبي قائم دون أثر مخزني.',
        ),
      ]),
    if (_noteText(detail) != null)
      InvoiceSection('البيان', [InvoiceField.note('ملاحظات الفاتورة', _noteText(detail)!)]),
  ];
}

/// كتلة الحقول: بيانات الفاتورة، المورد والمخزن، ثم المحاسبة — ثلاثة في السطر.
/// The field block: invoice data, supplier & store, then accounting — three per line.
pw.Widget _infoBlock(PurchaseInvoiceDetail detail) {
  return invoiceInfoBlock([
    InvoiceSection('بيانات الفاتورة', [
      InvoiceField.key('رقم الفاتورة', '${detail.billNo} / ${detail.year}'),
      InvoiceField('الرقم اليدوي', detail.manualBillNo?.toString() ?? '—'),
      InvoiceField('فاتورة المورد', detail.provBill ?? '—'),
      InvoiceField.last('تاريخ الفاتورة', purchaseFormatDate(detail.date)),
    ]),
    InvoiceSection('المورد والمخزن', [
      InvoiceField.key('المورد', detail.provName ?? '—'),
      InvoiceField('المخزن', detail.storeName ?? '—'),
      InvoiceField('رقم المخزن', detail.storeNo?.toString() ?? '—'),
      InvoiceField.last('نوع الفاتورة', detail.typeLabel),
    ]),
    InvoiceSection('المحاسبة والعملة', [
      InvoiceField('الحساب المدين', detail.accName ?? detail.accNo?.toString() ?? '—'),
      InvoiceField('الحساب الدائن', detail.accName1 ?? detail.accNo1?.toString() ?? '—'),
      InvoiceField('العملة', detail.curNo1 == 1 ? 'ريال يمني' : 'عملة ${detail.curNo1}'),
      InvoiceField.last(
        'سعر الصرف',
        detail.curNo1 == 1 ? '—' : purchaseNumber(detail.curPrice1),
      ),
    ]),
    InvoiceSection('القيد المحاسبي', [
      InvoiceField('رقم القيد', detail.entryNo?.toString() ?? '—'),
      InvoiceField('الحالة', detail.posted ? 'مرحّلة' : 'غير مرحّلة'),
      InvoiceField('عدد السطور', '${detail.lines.length}'),
      InvoiceField.last('أدخلها', detail.createdByName ?? '—'),
    ]),
  ]);
}

/// جدول الأصناف: عمود للمعادل بالريال بجانب الإجمالي بعملة الفاتورة.
/// The items table: a riyal-equivalent column beside the invoice-currency total.
pw.Widget _itemsTable(PurchaseInvoiceDetail detail) {
  final rows = <pw.TableRow>[
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBg),
      children: reversedCells([
        pdfTh('رقم الصنف'),
        pdfTh('الصنف'),
        pdfTh('الصنف الفرعي'),
        pdfTh('الكمية'),
        pdfTh('السعر'),
        pdfTh('الخصم'),
        pdfTh('الإجمالي'),
        pdfTh('معادل بالريال'),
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
      0: pw.FlexColumnWidth(0.6),
      1: pw.FlexColumnWidth(2.7),
      2: pw.FlexColumnWidth(2.4),
      3: pw.FlexColumnWidth(1.0),
      4: pw.FlexColumnWidth(1.2),
      5: pw.FlexColumnWidth(1.0),
      6: pw.FlexColumnWidth(1.4),
      7: pw.FlexColumnWidth(1.5),
    },
    children: rows,
  );
}

/// شريط الخلاصة: الصافي ومعادل الريال مميّزان بخط أساس أزرق — بلا مربعات.
/// The totals strip: net and its riyal equivalent carry a blue baseline rule — no boxes.
pw.Widget _totalsStrip(PurchaseInvoiceDetail detail) {
  return invoiceTotalsRow([
    InvoiceTotalsItem('الإجمالي', purchaseNumber(detail.total)),
    InvoiceTotalsItem('الخصم', purchaseNumber(detail.discount)),
    InvoiceTotalsItem('الصافي', purchaseNumber(detail.net), highlight: true),
    InvoiceTotalsItem('معادل الريال', purchaseNumber(detail.netBase), highlight: true),
  ]);
}
