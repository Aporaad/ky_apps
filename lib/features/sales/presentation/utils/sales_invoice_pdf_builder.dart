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

/// يبني PDF فاتورة مبيعات رسمية: ترويسة موحّدة + كتلة حقول مقسّمة بلا مربوعات
/// (بيانات الفاتورة / العميل / السداد) + جدول أصناف مخطط + شريط خلاصة بخطوط شعرية + التواقيع.
/// Builds a formal sales-invoice PDF: the unified letterhead, a boxed-free field block
/// grouped into document / customer / payment sections, a striped items table, a hairline
/// totals strip and the signatures.
///
/// القالب نفسه مشترك مع بقية الفواتير في `report_pdf_invoice.dart` — لا يُرسم أي مربع
/// فاصل بين الحقول؛ المجموعة تُعرَّف بشريط عنوان ذهبي وخط شعرّي فقط.
/// The template itself is shared with the other documents (`report_pdf_invoice.dart`) — no
/// separator box is ever drawn between fields; a group is defined by its gold caption band
/// and a hairline only.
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
        metaSection: invoiceMetaRow(
          rightText: salesJoin([
            'التاريخ: ${_dateText(detail.date)}',
            if (detail.billTypeLabel != null) 'النوع: ${detail.billTypeLabel}',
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
        // البيان يلي جدول الأصناف مباشرة — شريط الخلاصة يفتتحه خط شعرّي، فيبقى المستند
        // متصلاً بلا إطار حول النص الحر.
        // The note sits right under the items table; the totals strip opens with its own
        // hairline, so free text never needs a frame around it.
        if (_noteText(detail) != null) ...[
          pw.SizedBox(height: 6),
          invoiceInfoBlock([
            InvoiceSection('البيان', [InvoiceField.note('ملاحظات الفاتورة', _noteText(detail)!)]),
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

/// نص البيان إن وُجد، وإلا `null` — الحقل الفارغ لا يُطبع ولا يترك سطراً يتيماً.
/// The note when present, else null: an empty field is never printed as a stray line.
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

/// كتلة الحقول موزّعة ثلاث مجموعات: الفاتورة، العميل، السداد — ثلاثة حقول في السطر.
/// The field block split into three groups — invoice, customer, payment — three per line.
pw.Widget _infoBlock(SalesInvoiceDetail detail) {
  return invoiceInfoBlock([
    InvoiceSection('بيانات الفاتورة', [
      InvoiceField.key('رقم الفاتورة', detail.referenceLabel),
      InvoiceField('الرقم اليدوي', detail.manualBillNo?.toString() ?? '—'),
      InvoiceField('تاريخ الفاتورة', _dateText(detail.date)),
      InvoiceField.last('نوع الفاتورة', detail.billTypeLabel ?? '—'),
    ]),
    InvoiceSection('بيانات العميل', [
      InvoiceField.key(
        'اسم العميل',
        detail.custName.isEmpty ? 'عميل نقدي' : detail.custName,
      ),
      InvoiceField('الحساب المالي', detail.custNo?.toString() ?? '—'),
      InvoiceField('الفرع', detail.branchNo?.toString() ?? '—'),
    ]),
    InvoiceSection('السداد والعملة', [
      InvoiceField('نوع السداد', detail.paymentMethod ?? '—'),
      InvoiceField('العملة', detail.currencyLabel),
      InvoiceField('حالة السداد', detail.paymentStatus?.label ?? '—'),
    ]),
  ]);
}

/// جدول الأصناف: ترويسة ملونة وأسطر مخططة بالتبادل لسهولة القراءة الأفقية.
/// The items table: a colored header and alternating stripes for horizontal reading.
pw.Widget _itemsTable(SalesInvoiceDetail detail) {
  final rows = <pw.TableRow>[
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBg),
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
    columnWidths: const {
      0: pw.FlexColumnWidth(0.8),
      1: pw.FlexColumnWidth(4.2),
      2: pw.FlexColumnWidth(1.2),
      3: pw.FlexColumnWidth(1.6),
      4: pw.FlexColumnWidth(1.4),
      5: pw.FlexColumnWidth(1.8),
    },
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
