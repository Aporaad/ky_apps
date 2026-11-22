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

/// يبني PDF مردود مشتريات رسمياً: نفس قالب بقية المستندات بلا مربعات، وجدول يطابق
/// مردود المبيعات.
/// Builds a formal purchase-return PDF: the same box-free template as every document, with a
/// lines table mirroring the sales return.
///
/// ── رقم المردود في العنوان والتاريخ والنوع والفاتورة الأصلية في شريط التعريف — لا تُعاد.
///    الفرع ورقم المخزن وعدد السطور والحالة محذوفة؛ المخزن يُعرض باسمه (يُمرَّر من الشاشة)؛
///    العملة باسمها؛ وقسم القيد مُدمج في «المحاسبة والعملة».
/// ── Number in the title, date/type/origin in the top strip — never repeated. Branch, store
///    number, line-count and status are dropped; the store shows by NAME (passed in), the
///    currency by NAME, and the entry section is merged into accounting & currency.
Future<Uint8List> buildPurchaseReturnPdf({
  required ReportLetterheadInfo letterhead,
  required PurchaseReturnDetail detail,
  String? printedBy,
  String? currencyName,
  String? storeName,
}) async {
  final theme = await ReportPdfFonts.theme();
  final doc = pw.Document(theme: theme);
  final logo = await loadPdfLetterheadLogo(height: 64);
  final title = 'مردود مشتريات رقم ${detail.titleLabel}';
  final currency = _currencyLabel(detail.curNo, currencyName);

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
          ], separator: '   |   '),
          // «طُبعت بواسطة» في التذييل الرسمي وحده — لا تكرار في الشريط العلوي.
          // «Printed by» lives in the official footer only — never duplicated in the top strip.
        ),
      ),
      // العملة مذكورة في قسم «المحاسبة والعملة»، فلا تتكرر في تذييل الورقة.
      // The currency is already in accounting & currency — never repeated in the page footer.
      footer: (context) => buildReportPdfFooter(context),
      build: (context) => [
        _infoBlock(detail, currency, storeName),
        pw.SizedBox(height: 8),
        _itemsTable(detail),
        pw.SizedBox(height: 6),
        _totalsStrip(detail),
        pw.SizedBox(height: 10),
        pdfSignatures(keeper: 'توقيع أمين المخزن'),
      ],
    ),
  );

  return doc.save();
}

/// اسم العملة للعرض / currency name for display.
String _currencyLabel(int curNo, String? name) {
  // اسم العملة من جدول CURRENCY يسبق أي افتراض؛ «ريال يمني» احتياطٌ عند غيابه فقط.
  // The CURRENCY table's name always wins; «ريال يمني» is only a fallback when it is absent.
  final resolved = name?.trim();
  if (resolved != null && resolved.isNotEmpty) return resolved;
  return curNo == 1 ? 'ريال يمني' : 'عملة $curNo';
}

/// مرجع الفاتورة الأصلية «رقم / سنة» أو «—» عند غيابه.
/// The source invoice as «number / year», or a bare dash when absent.
String _originLabel(PurchaseReturnDetail detail) {
  if (detail.billNo == null || detail.billYear == null) return '—';
  return '${detail.billNo} / ${detail.billYear}';
}

/// كتلة الحقول: «البيان» و«أدخلها» في سطر أخير واحد داخل قسم التفاصيل،
/// ثم المورد والمخزن، فالمحاسبة والعملة.
/// The field block: «البيان» and «أدخلها» share the details section's final row, then
/// supplier & store, then accounting & currency.
pw.Widget _infoBlock(
  PurchaseReturnDetail detail,
  String currency,
  String? storeName,
) {
  final note = detail.details?.trim();
  final hasNote = note != null && note.isNotEmpty;
  return invoiceInfoBlock([
    InvoiceSection('تفاصيل المردود', [
      // السطر الأخير: «البيان» عرضاً و«أدخلها» بعده في السطر نفسه.
      // Last row: the note wide, the entering user beside it on the very same line.
      if (hasNote) InvoiceField('البيان', note, flex: 3, startLine: true),
      InvoiceField.last('أدخلها', detail.createdByName ?? '—', flex: hasNote ? 1 : 4),
    ]),
    InvoiceSection('المورد والمخزن', [
      InvoiceField.key('المورد', detail.provName ?? '—'),
      InvoiceField('المخزن', storeName ?? '—'),
    ]),
    InvoiceSection('المحاسبة والعملة', [
      InvoiceField('الحساب المدين', detail.accNo?.toString() ?? '—'),
      InvoiceField('الحساب الدائن', detail.accNo1?.toString() ?? '—'),
      InvoiceField('رقم القيد', detail.entryNo?.toString() ?? '—'),
      InvoiceField('العملة', currency),
      // عملة النظام (1) لا سعر صرف لها — الحقل للعملات الأجنبية فقط.
      // System currency (1) has no exchange rate — the field is foreign-only.
      if (detail.curNo != 1) InvoiceField('سعر الصرف', purchaseNumber(detail.curPrice)),
    ]),
  ]);
}

/// جدول الأصناف المرتجعة — نفس بنية جدول مردود المبيعات.
/// The returned-items table — the sales-return structure.
pw.Widget _itemsTable(PurchaseReturnDetail detail) {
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
        decoration: pw.BoxDecoration(color: i.isOdd ? ReportPdfColors.rowStripe : null),
        children: reversedCells([
          pdfTd('${line.sanfNo}', fontSize: 7),
          pdfTd(line.displayName, align: pw.TextAlign.right),
          pdfTd(purchaseNumber(line.qty)),
          pdfTd(purchaseNumber(line.price)),
          pdfTd(purchaseNumber(line.total), bold: true),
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

/// شريط الخلاصة: الصافي ومعادل الريال مميّزان بخط أساس أزرق — بلا مربعات.
/// The totals strip: net and its riyal equivalent carry a blue baseline rule — no boxes.
pw.Widget _totalsStrip(PurchaseReturnDetail detail) {
  return invoiceTotalsRow([
    InvoiceTotalsItem('الإجمالي', purchaseNumber(detail.total)),
    InvoiceTotalsItem('الخصم', purchaseNumber(detail.discount)),
    InvoiceTotalsItem('الصافي', purchaseNumber(detail.net), highlight: true),
    // المعادل يُطبع للعملات الأجنبية فقط؛ عملة النظام لا معادل لها.
    // The equivalent prints for foreign currencies only; system currency has none.
    if (detail.curNo != 1)
      InvoiceTotalsItem('معادل الريال', purchaseNumber(detail.netBase), highlight: true),
  ]);
}
