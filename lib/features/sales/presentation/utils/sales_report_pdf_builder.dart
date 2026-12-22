import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/utils/report_pdf_arabic.dart';
import '../../../../core/utils/report_pdf_fonts.dart';
import '../../../../core/utils/report_pdf_letterhead.dart';
import '../../../../core/utils/report_pdf_page.dart';
import '../../data/models/sales_invoice_summary_model.dart';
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

  doc.addPage(
    pw.MultiPage(
      maxPages: kReportPdfMaxPages,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
      textDirection: pw.TextDirection.rtl,
      header:
          (context) => buildReportPdfHeader(
            letterhead: letterhead,
            title: 'تقرير المبيعات',
            logo: logo,
            metaSection: _metaSection(params),
          ),
      footer: (context) => buildReportPdfFooter(context),
      build:
          (context) => [
            _summaryGrid(report.summary),
            pw.SizedBox(height: 10),
            _sectionTitle('التوزيع حسب حالة السداد'),
            _sliceTable(report.byStatus, 'الحالة'),
            _sectionTitle('التوزيع حسب نوع الفاتورة'),
            _sliceTable(
              report.byBillType.isNotEmpty
                  ? report.byBillType
                  : report.byStatus,
              'نوع الفاتورة',
            ),
            if (report.byCategory.isNotEmpty) ...[
              pw.SizedBox(height: 10),
              _sectionTitle('التوزيع حسب الفئة'),
              _sliceTable(report.byCategory, 'الفئة'),
            ],
            if (report.mainGroupsStats.isNotEmpty) ...[
              pw.SizedBox(height: 10),
              _sectionTitle('المجموعات الرئيسية'),
              _groupTable(report.mainGroupsStats, 'المجموعة الرئيسية'),
            ],
            if (report.subGroupsStats.isNotEmpty) ...[
              pw.SizedBox(height: 10),
              _sectionTitle('المجموعات الفرعية'),
              _groupTable(report.subGroupsStats, 'المجموعة الفرعية'),
            ],
            pw.SizedBox(height: 10),
            if (report.topItems.isNotEmpty ||
                report.topCustomers.isNotEmpty) ...[
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        _sectionTitle('أعلى الأصناف مبيعاً'),
                        _rankTable(report.topItems, 'الصنف'),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 10),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        _sectionTitle('أعلى العملاء'),
                        _rankTable(report.topCustomers, 'العميل'),
                      ],
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 10),
            ],
            _sectionTitle('تفاصيل الفواتير (${report.rows.length})'),
            _detailTable(report.rows, report.summary),
            if (report.returnRows.isNotEmpty) ...[
              pw.SizedBox(height: 10),
              _sectionTitle('مردود المبيعات (${report.returnRows.length})'),
              _returnsTable(report.returnRows, report.summary),
            ],
            pw.SizedBox(height: 12),
            pdfSignatures(),
          ],
    ),
  );

  return doc.save();
}

pw.Widget _metaSection(SalesReportParams params) {
  final periodLabel = switch (params.periodType) {
    'daily' => 'يومي',
    'weekly' => 'أسبوعي',
    'yearly' => 'سنوي',
    _ => 'شهري',
  };
  final filters = <String>[
    if (params.fromDate != null || params.toDate != null)
      'الفترة: ${params.fromDate == null ? '' : 'من ${_d(params.fromDate!)}'} ${params.toDate == null ? '' : 'إلى ${_d(params.toDate!)}'}'
          .trim(),
    if (params.billTypes.isNotEmpty) 'نوع المبيعات: ${params.billTypes.map((e) => e == 1
          ? 'نقدي'
          : e == 2
          ? 'آجل'
          : 'نوع $e').join('، ')}',
    'نوع المبيعات: ${params.billTypes.map((e) => e == 1
        ? 'نقدي'
        : e == 2
        ? 'آجل'
        : e == 3
        ? 'متعدد'
        : 'نوع $e').join('، ')}',
    if (params.paymentStatuses.isNotEmpty)
      'حالة السداد: ${params.paymentStatuses.map((k) => SalesPaymentStatus.fromKey(k)?.label ?? k).join('، ')}',
    if (params.minAmount != null || params.maxAmount != null)
      'المبلغ: ${params.minAmount ?? 0} - ${params.maxAmount ?? '∞'}',
    'العرض: $periodLabel',
  ];

  return pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      pw.Text(
        pdfArabic(
          filters.isEmpty ? 'جميع الفترات والبيانات' : filters.join('   |   '),
        ),
        style: const pw.TextStyle(fontSize: 8.5),
        textDirection: kPdfShapedTextDirection,
      ),
      pw.Text(
        pdfArabic('تاريخ التقرير: ${_d(DateTime.now())}'),
        style: const pw.TextStyle(
          fontSize: 8,
          color: ReportPdfColors.subtleText,
        ),
        textDirection: kPdfShapedTextDirection,
      ),
    ],
  );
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
  pw.Widget cell(String label, String value, {bool highlight = false}) =>
      pw.Container(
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
              style: const pw.TextStyle(
                fontSize: 7,
                color: ReportPdfColors.subtleText,
              ),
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
          pw.Expanded(
            child: cell('الصافي', salesNumber(s.net), highlight: true),
          ),
        ],
      ),
      pw.SizedBox(height: 4),
      pw.Row(
        children: [
          pw.Expanded(child: cell('المدفوع', salesNumber(s.paid))),
          pw.SizedBox(width: 4),
          pw.Expanded(child: cell('المتبقي', salesNumber(s.remaining))),
          pw.SizedBox(width: 4),
          pw.Expanded(
            child: cell(
              'المردودات (${s.returnsCount})',
              salesNumber(s.returnsTotal),
            ),
          ),
          pw.SizedBox(width: 4),
          pw.Expanded(
            child: cell(
              'الصافي بعد المردودات',
              salesNumber(s.netAfterReturns),
              highlight: true,
            ),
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

pw.Widget _groupTable(List<SalesReportGroupStat> items, String firstCol) {
  if (items.isEmpty) return _empty();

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
          pdfTh('عدد المبيعات'),
          pdfTh('صافي إجمالي المبلغ'),
        ]),
      ),
      ...items.map(
        (g) => pw.TableRow(
          children: reversedCells([
            pdfTd(g.name, align: pw.TextAlign.right),
            pdfTd('${g.salesCount}'),
            pdfTd(salesNumber(g.netAmount)),
          ]),
        ),
      ),
    ],
  );
}

pw.Widget _returnsTable(List<SalesReportReturnRow> rows, SalesReportSummary s) {
  if (rows.isEmpty) return _empty();

  return pw.Table(
    border: pw.TableBorder.all(color: ReportPdfColors.border, width: 0.4),
    columnWidths: const {
      0: pw.FlexColumnWidth(1.2),
      1: pw.FlexColumnWidth(1.4),
      2: pw.FlexColumnWidth(2.6),
      3: pw.FlexColumnWidth(1.2),
      4: pw.FlexColumnWidth(1.1),
      5: pw.FlexColumnWidth(1.2),
      6: pw.FlexColumnWidth(1.1),
    },
    children: [
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBg),
        children: reversedCells([
          pdfTh('رقم'),
          pdfTh('التاريخ'),
          pdfTh('العميل'),
          pdfTh('الإجمالي'),
          pdfTh('الخصم'),
          pdfTh('الصافي'),
          pdfTh('النوع'),
        ]),
      ),
      ...rows.map(
        (r) => pw.TableRow(
          children: reversedCells([
            pdfTd(r.referenceLabel),
            pdfTd(r.date ?? '—'),
            pdfTd(
              r.custName.isEmpty ? '—' : r.custName,
              align: pw.TextAlign.right,
            ),
            pdfTd(salesNumber(r.total)),
            pdfTd(salesNumber(r.discount)),
            pdfTd(salesNumber(r.net)),
            pdfTd(r.billTypeLabel),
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

pw.Widget _detailTable(List<SalesReportRow> rows, SalesReportSummary summary) {
  if (rows.isEmpty) return _empty();

  // صف الإجمالي الختامي / the footer totals row.
  final footerRow = pw.TableRow(
    decoration: const pw.BoxDecoration(color: ReportPdfColors.rowStripe),
    children: reversedCells([
      pdfTd('المجموع', fontSize: 7, bold: true),
      pdfTd('${rows.length} ف', fontSize: 7, bold: true),
      pdfTd('—', fontSize: 7),
      pdfTd(salesNumber(summary.total), fontSize: 7, bold: true),
      pdfTd(salesNumber(summary.net), fontSize: 7, bold: true),
      pdfTd(salesNumber(summary.paid), fontSize: 7, bold: true),
      pdfTd(salesNumber(summary.remaining), fontSize: 7, bold: true),
    ]),
  );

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
      ...rows.indexed.map(
        (entry) => pw.TableRow(
          decoration: pw.BoxDecoration(
            color: entry.$1.isOdd ? ReportPdfColors.rowStripe : null,
          ),
          children: reversedCells([
            pdfTd(entry.$2.referenceLabel, fontSize: 7),
            pdfTd(entry.$2.date ?? '—', fontSize: 7),
            pdfTd(
              entry.$2.custName.isEmpty ? '—' : entry.$2.custName,
              fontSize: 7,
              align: pw.TextAlign.right,
            ),
            pdfTd(salesNumber(entry.$2.total), fontSize: 7),
            pdfTd(salesNumber(entry.$2.net), fontSize: 7),
            pdfTd(salesNumber(entry.$2.amountPaid), fontSize: 7),
            pdfTd(salesNumber(entry.$2.remaining), fontSize: 7),
          ]),
        ),
      ),
      footerRow,
    ],
  );
}

pw.Widget _empty() => pw.Text(
  pdfArabic('لا بيانات لعرضها'),
  style: const pw.TextStyle(fontSize: 8, color: ReportPdfColors.subtleText),
  textDirection: kPdfShapedTextDirection,
);
