import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/utils/report_pdf_arabic.dart';
import '../../../../core/utils/report_pdf_fonts.dart';
import '../../../../core/utils/report_pdf_letterhead.dart';
import '../../../../core/utils/report_pdf_page.dart';
import '../../data/models/purchase_meta_models.dart';
import '../../data/models/purchase_parse.dart';
import '../providers/purchases_providers.dart';

/// يبني PDF تقرير المشتريات: ملخص بمعادل الريال + توزيع شهري + موردون + أنواع + عملات +
/// أعلى الأصناف + جدول مستندات.
/// Builds the purchases-report PDF: summary in riyal equivalents, monthly distribution,
/// suppliers, types, currencies, top items and the document table.
///
/// ── كل مبلغ في هذا التقرير بالريال: مبالغ المستندات بعملات مختلفة، وجمعها بلا معادل خطأ
///    محاسبي لا مجرد اختلاف عرض.
/// ── Every figure here is in riyals: document amounts arrive in different currencies, and
///    summing them without the equivalent is an accounting error, not a display preference.
Future<Uint8List> buildPurchaseReportPdf({
  required ReportLetterheadInfo letterhead,
  required PurchaseReport report,
  required PurchaseReportParams params,
  String? printedBy,
}) async {
  final theme = await ReportPdfFonts.theme();
  final doc = pw.Document(theme: theme);
  final logo = await loadPdfLetterheadLogo(height: 46);

  doc.addPage(
    pw.MultiPage(
      maxPages: kReportPdfMaxPages,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
      textDirection: pw.TextDirection.rtl,
      header: (context) => buildReportPdfHeader(
        letterhead: letterhead,
        title: 'تقرير المشتريات',
        logo: logo,
        metaSection: pdfDateRangeRow(
          fromDate: _date(params.fromDate),
          toDate: _date(params.toDate),
          // اسم الطابع في التذييل الرسمي وحده — لا تكرار في الشريط العلوي.
          // The printer's name lives in the official footer only — never duplicated above.
        ),
      ),
      footer: (context) => buildReportPdfFooter(context, currency: 'كل المبالغ بمعادل الريال'),
      build: (context) => [
        _summary(report.summary),
        pw.SizedBox(height: 8),
        _section('التوزيع الشهري', _monthlyTable(report.monthly)),
        pw.SizedBox(height: 8),
        _section('أعلى الموردين', _supplierTable(report.suppliers)),
        pw.SizedBox(height: 8),
        _section('حسب نوع السداد والعملة', _typeCurrencyTable(report.types, report.currencies)),
        pw.SizedBox(height: 8),
        _section('أعلى الأصناف حركة', _itemsTable(report.topItems)),
        pw.SizedBox(height: 8),
        _section('المستندات', _documentsTable(report.documents)),
        pw.SizedBox(height: 6),
        pw.Text(
          pdfArabic('الحد الأقصى لجدول المستندات في التقرير الواحد: 200 مستند.'),
          style: const pw.TextStyle(fontSize: 6.5, color: ReportPdfColors.subtleText),
          textDirection: kPdfShapedTextDirection,
        ),
        pw.SizedBox(height: 10),
        pdfSignatures(),
      ],
    ),
  );

  return doc.save();
}

String? _date(DateTime? value) => value == null ? null : purchaseIsoDate(value);

pw.Widget _section(String title, pw.Widget child) {
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        color: ReportPdfColors.headerBg,
        child: pw.Text(
          pdfArabic(title),
          style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
          textDirection: kPdfShapedTextDirection,
        ),
      ),
      child,
    ],
  );
}

pw.Widget _summary(PurchaseReportSummary summary) {
  pw.Widget cell(String label, String value, {bool highlight = false}) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 3),
        decoration: highlight
            ? pw.BoxDecoration(
                border: pw.Border.all(color: ReportPdfColors.accentBlue, width: 0.7),
                borderRadius: pw.BorderRadius.circular(3),
              )
            : null,
        child: pw.Column(
          children: [
            pw.Text(
              pdfArabic(label),
              style: const pw.TextStyle(fontSize: 6.5, color: ReportPdfColors.subtleText),
              textDirection: kPdfShapedTextDirection,
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              pdfArabic(value),
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: highlight ? ReportPdfColors.accentBlue : PdfColors.black,
              ),
              textDirection: kPdfShapedTextDirection,
            ),
          ],
        ),
      ),
    );
  }

  return pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: ReportPdfColors.border, width: 0.5),
      borderRadius: pw.BorderRadius.circular(3),
      color: ReportPdfColors.rowStripe,
    ),
    child: pw.Row(
      children: [
        cell('الفواتير', summary.invoiceCount.toString()),
        cell('صافي الفواتير', purchaseNumber(summary.invoiceNet)),
        cell('المردودات', summary.returnCount.toString()),
        cell('صافي المردودات', purchaseNumber(summary.returnNet)),
        cell('الصافي', purchaseNumber(summary.net)),
        cell('معادل الريال', purchaseNumber(summary.netBase), highlight: true),
        cell('متوسط الفاتورة', purchaseNumber(summary.averageInvoice)),
      ],
    ),
  );
}

pw.Widget _monthlyTable(List<PurchaseMonthlyPoint> points) {
  final rows = <pw.TableRow>[
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: ReportPdfColors.rowStripe),
      children: reversedCells([
        pdfTh('الشهر'),
        pdfTh('فواتير'),
        pdfTh('قيمة الفواتير'),
        pdfTh('مردودات'),
        pdfTh('قيمة المردودات'),
        pdfTh('الصافي'),
      ]),
    ),
  ];

  for (final point in points) {
    rows.add(
      pw.TableRow(
        children: reversedCells([
          pdfTd(point.month, fontSize: 7.5),
          pdfTd(point.invoiceCount.toString(), fontSize: 7.5),
          pdfTd(purchaseNumber(point.invoiceBase), fontSize: 7.5),
          pdfTd(point.returnCount.toString(), fontSize: 7.5),
          pdfTd(purchaseNumber(point.returnBase), fontSize: 7.5),
          pdfTd(purchaseNumber(point.netBase), bold: true, fontSize: 7.5),
        ]),
      ),
    );
  }

  return pw.Table(
    border: pw.TableBorder.all(color: ReportPdfColors.border, width: 0.4),
    children: rows,
  );
}

pw.Widget _supplierTable(List<PurchaseSupplierSlice> suppliers) {
  final rows = <pw.TableRow>[
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: ReportPdfColors.rowStripe),
      children: reversedCells([
        pdfTh('المورد'),
        pdfTh('فواتير'),
        pdfTh('قيمة الفواتير'),
        pdfTh('مردودات'),
        pdfTh('صافي المردودات'),
        pdfTh('الصافي'),
      ]),
    ),
  ];

  for (final supplier in suppliers) {
    rows.add(
      pw.TableRow(
        children: reversedCells([
          pdfTd(supplier.name, align: pw.TextAlign.right, fontSize: 7.5),
          pdfTd(supplier.invoiceCount.toString(), fontSize: 7.5),
          pdfTd(purchaseNumber(supplier.invoiceBase), fontSize: 7.5),
          pdfTd(supplier.returnCount.toString(), fontSize: 7.5),
          pdfTd(purchaseNumber(supplier.returnBase), fontSize: 7.5),
          pdfTd(purchaseNumber(supplier.netBase), bold: true, fontSize: 7.5),
        ]),
      ),
    );
  }

  return pw.Table(
    border: pw.TableBorder.all(color: ReportPdfColors.border, width: 0.4),
    columnWidths: const {
      0: pw.FlexColumnWidth(3.2),
      1: pw.FlexColumnWidth(1),
      2: pw.FlexColumnWidth(1.6),
      3: pw.FlexColumnWidth(1),
      4: pw.FlexColumnWidth(1.6),
      5: pw.FlexColumnWidth(1.6),
    },
    children: rows,
  );
}

pw.Widget _typeCurrencyTable(
  List<PurchaseTypeSlice> types,
  List<PurchaseCurrencySlice> currencies,
) {
  final rows = <pw.TableRow>[
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: ReportPdfColors.rowStripe),
      children: reversedCells([
        pdfTh('البند'),
        pdfTh('فواتير'),
        pdfTh('قيمة الفواتير'),
        pdfTh('مردودات'),
        pdfTh('الصافي'),
      ]),
    ),
  ];

  for (final type in types) {
    rows.add(
      pw.TableRow(
        children: reversedCells([
          pdfTd('نوع السداد: ${type.label}', align: pw.TextAlign.right, fontSize: 7.5),
          pdfTd(type.invoiceCount.toString(), fontSize: 7.5),
          pdfTd(purchaseNumber(type.invoiceBase), fontSize: 7.5),
          pdfTd(type.returnCount.toString(), fontSize: 7.5),
          pdfTd(purchaseNumber(type.invoiceBase - type.returnBase), bold: true, fontSize: 7.5),
        ]),
      ),
    );
  }

  for (final currency in currencies) {
    rows.add(
      pw.TableRow(
        children: reversedCells([
          pdfTd('عملة ${currency.curNo}', align: pw.TextAlign.right, fontSize: 7.5),
          pdfTd(currency.invoiceCount.toString(), fontSize: 7.5),
          pdfTd(purchaseNumber(currency.invoiceBase), fontSize: 7.5),
          pdfTd(currency.returnCount.toString(), fontSize: 7.5),
          pdfTd(purchaseNumber(currency.invoiceBase - currency.returnBase), bold: true, fontSize: 7.5),
        ]),
      ),
    );
  }

  return pw.Table(
    border: pw.TableBorder.all(color: ReportPdfColors.border, width: 0.4),
    children: rows,
  );
}

pw.Widget _itemsTable(List<PurchaseTopItem> items) {
  final rows = <pw.TableRow>[
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: ReportPdfColors.rowStripe),
      children: reversedCells([
        pdfTh('الصنف'),
        pdfTh('مشترى'),
        pdfTh('مردود'),
        pdfTh('صافي الكمية'),
        pdfTh('صافي القيمة'),
      ]),
    ),
  ];

  for (final item in items) {
    rows.add(
      pw.TableRow(
        children: reversedCells([
          pdfTd(item.name, align: pw.TextAlign.right, fontSize: 7.5),
          pdfTd(purchaseNumber(item.purchasedQty), fontSize: 7.5),
          pdfTd(purchaseNumber(item.returnedQty), fontSize: 7.5),
          pdfTd(purchaseNumber(item.netQty), fontSize: 7.5),
          pdfTd(purchaseNumber(item.netBase), bold: true, fontSize: 7.5),
        ]),
      ),
    );
  }

  return pw.Table(
    border: pw.TableBorder.all(color: ReportPdfColors.border, width: 0.4),
    columnWidths: const {
      0: pw.FlexColumnWidth(3.6),
      1: pw.FlexColumnWidth(1.2),
      2: pw.FlexColumnWidth(1.2),
      3: pw.FlexColumnWidth(1.3),
      4: pw.FlexColumnWidth(1.6),
    },
    children: rows,
  );
}

pw.Widget _documentsTable(List<PurchaseReportDocument> documents) {
  final rows = <pw.TableRow>[
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: ReportPdfColors.rowStripe),
      children: reversedCells([
        pdfTh('النوع'),
        pdfTh('الرقم'),
        pdfTh('التاريخ'),
        pdfTh('المورد'),
        pdfTh('الصافي'),
        pdfTh('المعادل'),
        pdfTh('القيد'),
      ]),
    ),
  ];

  for (final document in documents) {
    rows.add(
      pw.TableRow(
        children: reversedCells([
          pdfTd(document.kindLabel, fontSize: 7),
          pdfTd('${document.docNo}/${document.docYear}', fontSize: 7),
          pdfTd(document.date ?? '—', fontSize: 7),
          pdfTd(document.provName ?? '—', align: pw.TextAlign.right, fontSize: 7),
          pdfTd(purchaseNumber(document.net), fontSize: 7),
          pdfTd(purchaseNumber(document.netBase), bold: true, fontSize: 7),
          pdfTd(document.entryNo?.toString() ?? '—', fontSize: 7),
        ]),
      ),
    );
  }

  return pw.Table(
    border: pw.TableBorder.all(color: ReportPdfColors.border, width: 0.4),
    columnWidths: const {
      0: pw.FlexColumnWidth(1.0),
      1: pw.FlexColumnWidth(1.1),
      2: pw.FlexColumnWidth(1.1),
      3: pw.FlexColumnWidth(2.8),
      4: pw.FlexColumnWidth(1.2),
      5: pw.FlexColumnWidth(1.2),
      6: pw.FlexColumnWidth(1.2),
    },
    children: rows,
  );
}
