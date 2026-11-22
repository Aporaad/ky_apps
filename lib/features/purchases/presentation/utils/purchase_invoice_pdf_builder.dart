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

/// يبني PDF فاتورة مشتريات رسمية: ترويسة موحّدة + كتلة حقول بلا مربعات + جدول أصناف مثل
/// فاتورة المبيعات (بعمود معادل) + شريط خلاصة + التواقيع.
/// Builds a formal purchase-invoice PDF: the unified letterhead, a box-free field block, an
/// items table mirroring the sales invoice (plus a riyal-equivalent column), a totals strip
/// and the signatures.
///
/// ── رقم الفاتورة في العنوان والتاريخ والنوع في شريط التعريف — لا يُعادان. الفرع ورقم
///    المخزن وعدد السطور والحالة محذوفة؛ قسم القيد مُدمج في «المحاسبة والعملة»؛ والعملة
///    تُعرض باسمها (يُمرَّر من الشاشة) لا برقمها.
/// ── The bill number is in the title and the date/type in the top strip — never repeated.
///    Branch, store number, line-count and status are dropped; the entry section is merged into
///    accounting & currency; the currency prints by NAME (passed in from the screen), not number.
Future<Uint8List> buildPurchaseInvoicePdf({
  required ReportLetterheadInfo letterhead,
  required PurchaseInvoiceDetail detail,
  String? printedBy,
  String? currencyName,
}) async {
  final theme = await ReportPdfFonts.theme();
  final doc = pw.Document(theme: theme);
  final logo = await loadPdfLetterheadLogo(height: 64);
  final title = 'فاتورة مشتريات رقم ${detail.titleLabel}';
  final currency = _currencyLabel(detail.curNo1, currencyName);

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
          ], separator: '   |   '),
          // «طُبعت بواسطة» في التذييل الرسمي وحده — لا تكرار في الشريط العلوي.
          // «Printed by» lives in the official footer only — never duplicated in the top strip.
        ),
      ),
      // العملة مذكورة في قسم «المحاسبة والعملة»، فلا تتكرر في تذييل الورقة.
      // The currency is already in accounting & currency — never repeated in the page footer.
      footer: (context) => buildReportPdfFooter(context),
      build: (context) => [
        _infoBlock(detail, currency),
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

/// اسم العملة: «ريال يمني» للرقم 1، وإلا الاسم المُمرَّر من الشاشة أو رقم احتياطي.
/// Currency name: «ريال يمني» for code 1, otherwise the name resolved by the screen, with a
/// numeric label only as a last resort.
String _currencyLabel(int curNo, String? name) {
  // اسم العملة من جدول CURRENCY يسبق أي افتراض؛ «ريال يمني» احتياطٌ عند غيابه فقط.
  // The CURRENCY table's name always wins; «ريال يمني» is only a fallback when it is absent.
  final resolved = name?.trim();
  if (resolved != null && resolved.isNotEmpty) return resolved;
  return curNo == 1 ? 'ريال يمني' : 'عملة $curNo';
}

/// كتلة الحقول: تفاصيل الفاتورة أولاً، ثم «البيان» و«أدخلها» في سطر أخير واحد،
/// ثم المورد والمخزن، فالمحاسبة والعملة.
/// The field block: invoice details first, then «البيان» and «أدخلها» in one final row of the
/// section, then supplier & store, then accounting & currency.
pw.Widget _infoBlock(PurchaseInvoiceDetail detail, String currency) {
  final note = detail.details?.trim();
  final hasNote = note != null && note.isNotEmpty;
  return invoiceInfoBlock([
    InvoiceSection('تفاصيل الفاتورة', [
      InvoiceField('الرقم اليدوي', detail.manualBillNo?.toString() ?? '—'),
      InvoiceField('فاتورة المورد', detail.provBill ?? '—'),
      if (!detail.storeIsStock)
        InvoiceField.note(
          'تنبيه',
          'مخزن مستثنى من أرصدة المخزون (مخزن قديم) — القيد المحاسبي قائم دون أثر مخزني.',
        ),
      // السطر الأخير: «البيان» عرضاً و«أدخلها» بعده في السطر نفسه.
      // Last row: the note wide, the entering user beside it on the very same line.
      if (hasNote) InvoiceField('البيان', note, flex: 3, startLine: true),
      InvoiceField.last('أدخلها', detail.createdByName ?? '—', flex: hasNote ? 1 : 4),
    ]),
    InvoiceSection('المورد والمخزن', [
      InvoiceField.key('المورد', detail.provName ?? '—'),
      InvoiceField('المخزن', detail.storeName ?? '—'),
    ]),
    InvoiceSection('المحاسبة والعملة', [
      InvoiceField('الحساب المدين', detail.accName ?? detail.accNo?.toString() ?? '—'),
      InvoiceField('الحساب الدائن', detail.accName1 ?? detail.accNo1?.toString() ?? '—'),
      InvoiceField('رقم القيد', detail.entryNo?.toString() ?? '—'),
      InvoiceField('العملة', currency),
      // عملة النظام (1) لا سعر صرف لها — الحقل للعملات الأجنبية فقط.
      // System currency (1) has no exchange rate — the field is foreign-only.
      if (detail.curNo1 != 1) InvoiceField('سعر الصرف', purchaseNumber(detail.curPrice1)),
    ]),
  ]);
}

/// جدول الأصناف — نفس بنية جدول فاتورة المبيعات مع عمود المعادل بالريال.
/// The items table — the sales-invoice structure plus the riyal-equivalent column.
pw.Widget _itemsTable(PurchaseInvoiceDetail detail) {
  // عمود «المعادل» لا معنى له في عملة النظام (1) — يظهر مع الأجنبية فقط.
  // The «equivalent» column is meaningless in system currency (1) — foreign only.
  final foreign = detail.curNo1 != 1;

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
        if (foreign) pdfTh('المعادل'),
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
          pdfTd(purchaseNumber(line.discount)),
          pdfTd(purchaseNumber(line.total), bold: true),
          if (foreign) pdfTd(purchaseNumber(line.stkTot), fontSize: 7.5),
        ]),
      ),
    );
  }

  return pw.Table(
    border: pw.TableBorder.all(color: ReportPdfColors.border, width: 0.4),
    columnWidths: reversedColumnWidths([
      const pw.FlexColumnWidth(0.7),
      const pw.FlexColumnWidth(3.3),
      const pw.FlexColumnWidth(1.1),
      const pw.FlexColumnWidth(1.5),
      const pw.FlexColumnWidth(1.2),
      const pw.FlexColumnWidth(1.7),
      if (foreign) const pw.FlexColumnWidth(1.7),
    ]),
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
    // المعادل يُطبع للعملات الأجنبية فقط؛ عملة النظام لا معادل لها.
    // The equivalent prints for foreign currencies only; system currency has none.
    if (detail.curNo1 != 1)
      InvoiceTotalsItem('معادل الريال', purchaseNumber(detail.netBase), highlight: true),
  ]);
}
