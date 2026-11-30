import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/utils/report_pdf_arabic.dart';
import '../../../../core/utils/report_pdf_fonts.dart';
import '../../../../core/utils/report_pdf_page.dart';
import '../../data/models/production_models.dart';
import 'cutting_reports_pdf_builder.dart';

/// بنّائو تقارير الاستلام من القص — نقل قوالب أوراكل الخمسة:
/// CUTTING_TO_DET (كشف استلام كلي)، CUTTING_TO_QTY (خلاصه استلام كلي حسب الموديل)،
/// CUTTING_FROM_QTY_ONE (خلاص استلام لقصاص واحد)، CUTTING_FROM_DONE_AMT (كشف المنجز)،
/// CUTTING_TO_UN (كشف الغير منجَز).
/// القوالب الأربعة الأولى تُبنى عبر المساعدين المشتركين مع واجهة التسليم،
/// والقسمان الأخيران كتلة مستقلة لكل قصاص: شريط الاسم ثم الصفوف ثم المجموع.
///
/// The five receive-from-cut report PDF builders — re-draws of the legacy Oracle
/// templates listed above. The first two families share the delivery builders'
/// helpers; the done and qty-one templates draw their own cutter blocks.
Future<Uint8List> buildCuttingReceiptDetPdf({
  required List<ProductionCutReportRow> rows,
  required String fromDate,
  required String toDate,
  required ReportLetterheadInfo letterhead,
}) => cuttingDetStyleReport(
  rows: rows,
  title: 'كشف الطلبات المستلمة من القصاصين في تاريخ',
  fromDate: fromDate,
  toDate: toDate,
  letterhead: letterhead,
  showTime: false,
);

/// كشف استلام كلي — أعمدة كشف المسلَّم مجمّعة حسب القصاص (CUTTING_TO_DET)
/// The global received report grouped per cutter (CUTTING_TO_DET).
Future<Uint8List> buildCuttingReceiptQtyPdf({
  required List<ProductionCutQtyRow> rows,
  required String fromDate,
  required String toDate,
  required ReportLetterheadInfo letterhead,
}) => cuttingQtyReport(
  rows: rows,
  fromDate: fromDate,
  toDate: toDate,
  title: 'خلاص استلام من القصاصين حسب الموديل',
  singleCutter: false,
  letterhead: letterhead,
);

/// خلاص استلام لقصاص واحد مع توقيع القصاص (CUTTING_FROM_QTY_ONE)
/// One cutter's receipt summary with the cutter signature box (CUTTING_FROM_QTY_ONE).
Future<Uint8List> buildCuttingReceiptQtyOnePdf({
  required List<ProductionCutQtyOneRow> rows,
  required String cutterName,
  required String fromDate,
  required String toDate,
  required ReportLetterheadInfo letterhead,
}) async {
  final theme = await ReportPdfFonts.theme();
  final doc = pw.Document(theme: theme);

  final carry = rows.where((row) => row.isCarry).toList(growable: false);
  final movements = rows.where((row) => !row.isCarry).toList(growable: false);
  final carryTotal = carry.fold<int>(0, (sum, row) => sum + row.qty);
  final movementTotal = movements.fold<int>(0, (sum, row) => sum + row.qty);
  final grandTotal = carryTotal + movementTotal;

  doc.addPage(
    pw.MultiPage(
      maxPages: kReportPdfMaxPages,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
      textDirection: pw.TextDirection.rtl,
      header: (context) => buildReportPdfHeader(
        letterhead: letterhead,
        title: 'خلاص استلام لقصاص حسب الموديل',
        metaSection: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Text(
              pdfArabic('القصاص: $cutterName'),
              style: const pw.TextStyle(fontSize: 10),
              textDirection: kPdfShapedTextDirection,
            ),
            pdfDateRangeRow(fromDate: fromDate, toDate: toDate),
          ],
        ),
      ),
      footer: (context) => buildReportPdfFooter(context),
      build: (context) => [
        // القالب القديم جدول ضيق واحد يتوسط الصفحة، يبدأ بالرصيد المرحّل ثم حركات الفترة
        // The legacy template: one narrow centered table, carry-forward first, then movements.
        pw.Container(
          alignment: pw.Alignment.center,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              _qtyOneTable(
                'رصيد مرحّل من ما قبل الفترة',
                carry,
                highlight: false,
              ),
              pw.SizedBox(height: 10),
              _qtyOneTable('حركات الفترة', movements, highlight: true),
              pw.SizedBox(height: 10),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    pdfArabic('رصيد مرحّل: $carryTotal'),
                    style: const pw.TextStyle(fontSize: 10),
                    textDirection: kPdfShapedTextDirection,
                  ),
                  pw.Text(
                    pdfArabic('إجمالي الفترة: $movementTotal'),
                    style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
                    textDirection: kPdfShapedTextDirection,
                  ),
                  pw.Text(
                    pdfArabic('الإجمالي العام: $grandTotal'),
                    style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
                    textDirection: kPdfShapedTextDirection,
                  ),
                ],
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 18),
        _cutterSignatureBox(),
      ],
    ),
  );

  return doc.save();
}

/// جدول ضيق واحد لشق من شقي خلاص القصاص الواحد
/// One narrow table for one branch of the single-cutter summary.
pw.Widget _qtyOneTable(
  String band,
  List<ProductionCutQtyOneRow> rows, {
  required bool highlight,
}) {
  final total = rows.fold<int>(0, (sum, row) => sum + row.qty);

  return pw.Column(
    children: [
      pw.Container(
        width: 320,
        padding: const pw.EdgeInsets.symmetric(vertical: 3),
        margin: const pw.EdgeInsets.only(top: 8),
        decoration: pw.BoxDecoration(
          color: highlight ? ReportPdfColors.headerBg : ReportPdfColors.rowStripe,
        ),
        child: pw.Center(
          child: pw.Text(
            pdfArabic(band),
            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            textDirection: kPdfShapedTextDirection,
          ),
        ),
      ),
      pw.Container(
        width: 320,
        child: pw.Table(
          border: pw.TableBorder.all(color: ReportPdfColors.border, width: 0.5),
          columnWidths: const {
            0: pw.FlexColumnWidth(1), // العدد
            1: pw.FlexColumnWidth(1.2), // غير منجز
            2: pw.FlexColumnWidth(1.2), // التاريخ
            3: pw.FlexColumnWidth(1.6), // الموديل
          },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBg),
              children: reversedCells([
                pdfTh('العدد'),
                pdfTh('غير منجز'),
                pdfTh('تاريخ'),
                pdfTh('الموديل'),
              ]),
            ),
            ...rows.map(
              (row) => pw.TableRow(
                children: reversedCells([
                  pdfTd('${row.qty}'),
                  pdfTd('${row.un}'),
                  pdfTd(row.date ?? ''),
                  pdfTd(row.styleName ?? ''),
                ]),
              ),
            ),
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: ReportPdfColors.rowStripe),
              children: reversedCells([
                pdfTd('$total', bold: true),
                pdfTd('المجموع', bold: true),
                pdfTd(''),
                pdfTd(''),
              ]),
            ),
          ],
        ),
      ),
    ],
  );
}

/// كشف الطلبات المنجَزة للقصاصين (CUTTING_FROM_DONE_AMT) — مجمّع حسب القصاص مع عمود
/// المحتسب للقصاص ومجموع عام أسفل الكشف.
/// The finished-orders report (CUTTING_FROM_DONE_AMT) — grouped per cutter with the
/// computed-cutter column and a grand total at the end.
Future<Uint8List> buildCuttingFromDonePdf({
  required List<ProductionCutReportRow> rows,
  required String fromDate,
  required String toDate,
  required ReportLetterheadInfo letterhead,
}) async {
  final theme = await ReportPdfFonts.theme();
  final doc = pw.Document(theme: theme);

  final groups = <String, List<ProductionCutReportRow>>{};
  final order = <String>[];
  for (final row in rows) {
    final key = row.cutterName.isEmpty ? '—' : row.cutterName;
    if (!groups.containsKey(key)) {
      groups[key] = [];
      order.add(key);
    }
    groups[key]!.add(row);
  }

  final grandQty = rows.fold<int>(0, (sum, row) => sum + row.qty);
  final grandCalc = rows.fold<double>(
    0,
    (sum, row) => sum + (row.calcCutter ?? 0),
  );

  doc.addPage(
    pw.MultiPage(
      maxPages: kReportPdfMaxPages,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
      textDirection: pw.TextDirection.rtl,
      header: (context) => buildReportPdfHeader(
        letterhead: letterhead,
        title: 'كشف الطلبات المنجزه للقصاصين في تاريخ',
        metaSection: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pdfDateRangeRow(fromDate: fromDate, toDate: toDate),
          ],
        ),
      ),
      footer: (context) => buildReportPdfFooter(context),
      build: (context) => [
        for (final name in order) ..._doneGroup(name, groups[name]!),
        pw.SizedBox(height: 10),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              pdfArabic('إجمالي العدد العام: $grandQty'),
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
              textDirection: kPdfShapedTextDirection,
            ),
            pw.Text(
              pdfArabic('إجمالي المحتسب للقصاصين: ${_num(grandCalc)}'),
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
              textDirection: kPdfShapedTextDirection,
            ),
          ],
        ),
      ],
    ),
  );

  return doc.save();
}

/// كتلة قصاص واحدة لكشف المنجز — شريط الاسم + الصفوف + مجموع العدد والمحتسب
/// One cutter block of the done report — name band, rows, qty and computed totals.
List<pw.Widget> _doneGroup(String name, List<ProductionCutReportRow> rows) {
  final totalQty = rows.fold<int>(0, (sum, row) => sum + row.qty);
  final totalCalc = rows.fold<double>(0, (sum, row) => sum + (row.calcCutter ?? 0));

  return [
    pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 6),
      margin: const pw.EdgeInsets.only(top: 8),
      decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBg),
      child: pw.Text(
        pdfArabic('اسم القصاص: $name'),
        style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold),
        textDirection: kPdfShapedTextDirection,
      ),
    ),
    pw.Table(
      border: pw.TableBorder.all(color: ReportPdfColors.border, width: 0.5),
      columnWidths: const {
        0: pw.FlexColumnWidth(1.0), // العدد
        1: pw.FlexColumnWidth(1.0), // المحتسب للقصاص
        2: pw.FlexColumnWidth(1.1), // البند
        3: pw.FlexColumnWidth(1.1), // الحالة
        4: pw.FlexColumnWidth(1.3), // تاريخ التسليم
        5: pw.FlexColumnWidth(1.3), // المورد
        6: pw.FlexColumnWidth(1.0), // تاريخ الفاتورة
        7: pw.FlexColumnWidth(1.0), // الفاتورة
        8: pw.FlexColumnWidth(1.3), // رقم الطلب
      },
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBg),
          children: reversedCells([
            pdfTh('العدد'),
            pdfTh('المحتسب للقصاص'),
            pdfTh('البند'),
            pdfTh('الحالة'),
            pdfTh('تاريخ التسليم'),
            pdfTh('المورد'),
            pdfTh('تاريخ الفاتورة'),
            pdfTh('الفاتورة'),
            pdfTh('رقم الطلب'),
          ]),
        ),
        ...rows.map(
          (row) => pw.TableRow(
            children: reversedCells([
              pdfTd('${row.qty}'),
              pdfTd(_num(row.calcCutter ?? 0)),
              pdfTd(row.styleName ?? ''),
              pdfTd(row.statusName ?? ''),
              pdfTd(row.deliveryDate ?? ''),
              pdfTd(row.custName ?? ''),
              pdfTd(row.billDate ?? ''),
              pdfTd(row.manualBillNo?.toString() ?? ''),
              pdfTd('${row.ohid}'),
            ]),
          ),
        ),
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: ReportPdfColors.rowStripe),
          children: reversedCells([
            pdfTd('$totalQty', bold: true),
            pdfTd(_num(totalCalc), bold: true),
            pdfTd('المجموع', bold: true),
            pdfTd(''),
            pdfTd(''),
            pdfTd(''),
            pdfTd(''),
            pdfTd(''),
            pdfTd(''),
          ]),
        ),
      ],
    ),
  ];
}

/// كشف الغير منجَز حتى تاريخ (CUTTING_TO_UN) — نفس أسرة كشف المسلَّم مع وقت التسليم
/// The unfinished report up to a date (CUTTING_TO_UN) — the received family with time.
Future<Uint8List> buildCuttingReceiptUnPdf({
  required List<ProductionCutReportRow> rows,
  required String toDate,
  required ReportLetterheadInfo letterhead,
}) => cuttingDetStyleReport(
  rows: rows,
  title: 'كشف الطلبات الغير منجزه عند القصاصين في تاريخ',
  fromDate: null,
  toDate: toDate,
  letterhead: letterhead,
  showTime: true,
);

/// مستطيل توقيع القصاص في قالب القصاص الواحد
/// The cutter-signature box of the single-cutter template.
pw.Widget _cutterSignatureBox() {
  return pw.Container(
    width: 220,
    height: 70,
    alignment: pw.Alignment.topCenter,
    padding: const pw.EdgeInsets.only(top: 4),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: ReportPdfColors.border, width: 0.8),
    ),
    child: pw.Text(
      pdfArabic('توقيع القصاص'),
      style: const pw.TextStyle(fontSize: 10),
      textDirection: kPdfShapedTextDirection,
    ),
  );
}

String _num(double value) {
  final rounded = value.roundToDouble();
  return rounded == value ? rounded.toInt().toString() : value.toString();
}
