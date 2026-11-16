import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/utils/report_pdf_arabic.dart';
import '../../../../core/utils/report_pdf_fonts.dart';
import '../../../../core/utils/report_pdf_letterhead.dart';
import '../../../../core/utils/report_pdf_page.dart';
import '../../data/models/sales_parse.dart';
import '../../data/models/sales_report_model.dart';
import '../providers/sales_providers.dart';

/// يبني PDF تقرير المبيعات الرسمي: ملخّص + توزيعات + أعلى الأصناف والعملاء + جدول تفصيلي.
/// Builds the formal sales-report PDF: the summary, the distributions, the top items/customers
/// and the detail table — on the app's unified letterhead and paged footer.
Future<Uint8List> buildSalesReportPdf({
  required ReportLetterheadInfo letterhead,
  required SalesReport report,
  required SalesReportParams params,
}) async {
  final theme = await ReportPdfFonts.theme();
  final doc = pw.Document(theme: theme);
  final logo = await loadPdfLetterheadLogo(height: 46);
  final from = params.fromDate == null ? null : _d(params.fromDate!);
  final to = params.toDate == null ? null : _d(params.toDate!);

  doc.addPage(
    pw.MultiPage(
      maxPages: kReportPdfMaxPages,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
      textDirection: pw.TextDirection.rtl,
      header: (context) => buildReportPdfHeader(
        letterhead: letterhead,
        title: 'تقرير المبيعات',
        logo: logo,
        metaSection: pdfDateRangeRow(fromDate: from, toDate: to),
      ),
      footer: (context) => buildReportPdfFooter(context),
      build: (context) => [
        _summaryGrid(report.summary),
        pw.SizedBox(height: 10),
        _sectionTitle('التوزيع حسب حالة السداد'),
        _sliceTable(report.byStatus, 'الحالة'),
        pw.SizedBox(height: 10),
        _sectionTitle('أعلى الأصناف مبيعاً'),
        _rankTable(report.topItems, 'الصنف'),
        pw.SizedBox(height: 10),
        _sectionTitle('أعلى العملاء'),
        _rankTable(report.topCustomers, 'العميل'),
        pw.SizedBox(height: 10),
        _sectionTitle('تفاصيل الفواتير (${report.rows.length})'),
        _detailTable(report.rows),
        pw.SizedBox(height: 12),
        pdfSignatures(),
      ],
    ),
  );

  return doc.save();
}

String _d(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

pw.Widget _sectionTitle(String text) => pw.Padding(
  padding: const pw.EdgeInsets.only(bottom: 4),
  child: pw.Text(
    pdfArabic(text),
    style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
    textDirection: kPdfShapedTextDirection,
  ),
);

pw.Widget _summaryGrid(SalesReportSummary s) {
  pw.Widget cell(String label, String value, {bool highlight = false}) => pw.Container(
    padding: const pw.EdgeInsets.all(6),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: ReportPdfColors.border, width: 0.4),
      color: highlight ? ReportPdfColors.rowStripe : null,
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          pdfArabic(label),
          style: const pw.TextStyle(fontSize: 7, color: ReportPdfColors.subtleText),
          textDirection: kPdfShapedTextDirection,
        ),
        pw.Text(
          pdfArabic(value),
          style: pw.TextStyle(
            fontSize: 8.5,
            fontWeight: pw.FontWeight.bold,
            color: highlight ? ReportPdfColors.accentBlue : PdfColors.black,
          ),
          textDirection: kPdfShapedTextDirection,
        ),
      ],
    ),
  );

  return pw.Column(
    children: [
      pw.Row(
        children: [
          pw.Expanded(child: cell('عدد الفواتير', '${s.billsCount}')),
          pw.SizedBox(width: 4),
          pw.Expanded(child: cell('الإجمالي', salesNumber(s.total))),
          pw.SizedBox(width: 4),
          pw.Expanded(child: cell('الخصم', salesNumber(s.discount))),
          pw.SizedBox(width: 4),
          pw.Expanded(child: cell('الصافي', salesNumber(s.net), highlight: true)),
        ],
      ),
      pw.SizedBox(height: 4),
      pw.Row(
        children: [
          pw.Expanded(child: cell('المدفوع', salesNumber(s.paid))),
          pw.SizedBox(width: 4),
          pw.Expanded(child: cell('المتبقي', salesNumber(s.remaining))),
          pw.SizedBox(width: 4),
          pw.Expanded(child: cell('المردودات (${s.returnsCount})', salesNumber(s.returnsTotal))),
          pw.SizedBox(width: 4),
          pw.Expanded(
            child: cell('الصافي بعد المردودات', salesNumber(s.netAfterReturns), highlight: true),
          ),
        ],
      ),
    ],
  );
}

pw.Widget _sliceTable(List<SalesReportSlice> slices, String firstCol) {
  if (slices.isEmpty) return _empty();

  return pw.Table(
    border: pw.TableBorder.all(color: ReportPdfColors.border, width: 0.4),
    columnWidths: const {
      0: pw.FlexColumnWidth(3),
      1: pw.FlexColumnWidth(1.2),
      2: pw.FlexColumnWidth(2),
    },
    children: [
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBg),
        children: reversedCells([
          pdfTh(firstCol),
          pdfTh('العدد'),
          pdfTh('القيمة'),
        ]),
      ),
      ...slices.map(
        (s) => pw.TableRow(
          children: reversedCells([
            pdfTd(s.key, align: pw.TextAlign.right),
            pdfTd('${s.count}'),
            pdfTd(salesNumber(s.amount)),
          ]),
        ),
      ),
    ],
  );
}

pw.Widget _rankTable(List<SalesReportRank> ranks, String firstCol) {
  if (ranks.isEmpty) return _empty();

  return pw.Table(
    border: pw.TableBorder.all(color: ReportPdfColors.border, width: 0.4),
    columnWidths: const {
      0: pw.FlexColumnWidth(4),
      1: pw.FlexColumnWidth(1.2),
      2: pw.FlexColumnWidth(2),
    },
    children: [
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBg),
        children: reversedCells([
          pdfTh(firstCol),
          pdfTh('عدد/كمية'),
          pdfTh('القيمة'),
        ]),
      ),
      ...ranks.map(
        (r) => pw.TableRow(
          children: reversedCells([
            pdfTd(r.label, align: pw.TextAlign.right),
            pdfTd('${r.count}'),
            pdfTd(salesNumber(r.value)),
          ]),
        ),
      ),
    ],
  );
}

pw.Widget _detailTable(List<SalesReportRow> rows) {
  if (rows.isEmpty) return _empty();

  return pw.Table(
    border: pw.TableBorder.all(color: ReportPdfColors.border, width: 0.4),
    columnWidths: const {
      0: pw.FlexColumnWidth(1.3),
      1: pw.FlexColumnWidth(1.2),
      2: pw.FlexColumnWidth(3.2),
      3: pw.FlexColumnWidth(1.6),
      4: pw.FlexColumnWidth(1.6),
      5: pw.FlexColumnWidth(1.6),
      6: pw.FlexColumnWidth(1.4),
    },
    children: [
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBg),
        children: reversedCells([
          pdfTh('رقم', fontSize: 7.5),
          pdfTh('التاريخ', fontSize: 7.5),
          pdfTh('العميل', fontSize: 7.5),
          pdfTh('الإجمالي', fontSize: 7.5),
          pdfTh('الصافي', fontSize: 7.5),
          pdfTh('المدفوع', fontSize: 7.5),
          pdfTh('المتبقي', fontSize: 7.5),
        ]),
      ),
      ...rows.map(
        (r) => pw.TableRow(
          children: reversedCells([
            pdfTd(r.referenceLabel, fontSize: 7),
            pdfTd(r.date ?? '—', fontSize: 7),
            pdfTd(r.custName.isEmpty ? '—' : r.custName, fontSize: 7, align: pw.TextAlign.right),
            pdfTd(salesNumber(r.total), fontSize: 7),
            pdfTd(salesNumber(r.net), fontSize: 7),
            pdfTd(salesNumber(r.amountPaid), fontSize: 7),
            pdfTd(salesNumber(r.remaining), fontSize: 7),
          ]),
        ),
      ),
    ],
  );
}

pw.Widget _empty() => pw.Text(
  pdfArabic('لا بيانات لعرضها'),
  style: const pw.TextStyle(fontSize: 8, color: ReportPdfColors.subtleText),
  textDirection: kPdfShapedTextDirection,
);
