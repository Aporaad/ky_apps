import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/utils/report_pdf_arabic.dart';
import '../../../../core/utils/report_pdf_fonts.dart';
import '../../../../core/utils/report_pdf_page.dart';
import '../../data/models/tailor_models.dart';

/// بنّائو تقارير الخياطين — نقل حرفي لقوالب أوراكل الأربعة:
/// CUTTING_TO_DET (كشف الطلبات المسلمة للخياطين)، CUTTING_TO_UN (كشف غير المنجز)،
/// CUTTING_TO_QTY (خلاص التسليم حسب الموديل للجميع)، CUTTING_TO_QTY_ONE (خلاص لخياط واحد).
/// أصبحت كل مجموعة خياط كتلة مستقلة: شريط اسم الخياط ثم الصفوف ثم المجموع.
///
/// The four tailor-report PDF builders — faithful re-draws of the legacy Oracle Reports
/// templates listed above. Each tailor group is one block: a name band, its rows, its total.
Future<Uint8List> buildTailorToDetPdf({
  required List<TailorCutReportRow> rows,
  required String fromDate,
  required String toDate,
  required ReportLetterheadInfo letterhead,
}) => tailorDetStyleReport(
  rows: rows,
  title: 'كشف الطلبات المسلمة للخياطين في تاريخ',
  fromDate: fromDate,
  toDate: toDate,
  letterhead: letterhead,
  showTime: false,
);

Future<Uint8List> buildTailorToUnPdf({
  required List<TailorCutReportRow> rows,
  required String toDate,
  required ReportLetterheadInfo letterhead,
}) => tailorDetStyleReport(
  rows: rows,
  title: 'كشف الطلبات الغير منجزه عند الخياطين في تاريخ',
  fromDate: null,
  toDate: toDate,
  letterhead: letterhead,
  showTime: true,
);

/// كشفا DET/UN: أعمدة (رقم الطلب | الفاتورة | اسم الخياط | تاريخ الفاتورة |
/// المورد | تاريخ التسليم [- وقت التسليم] | الحالة | البند | العدد) مجمّعة حسب الخياط
/// The DET/UN family: the grouped columns above, one block per tailor.
Future<Uint8List> tailorDetStyleReport({
  required List<TailorCutReportRow> rows,
  required String title,
  required String? fromDate,
  required String toDate,
  required bool showTime,
  required ReportLetterheadInfo letterhead,
}) async {
  final theme = await ReportPdfFonts.theme();
  final doc = pw.Document(theme: theme);

  // المجموعات بترتيب الظهور مع الحفاظ على ترتيب صفوف الخادم
  // Grouped blocks in appearance order, server row order preserved.
  final groups = <String, List<TailorCutReportRow>>{};
  final order = <String>[];
  for (final row in rows) {
    final key = row.tailorName.isEmpty ? '—' : row.tailorName;
    if (!groups.containsKey(key)) {
      groups[key] = [];
      order.add(key);
    }
    groups[key]!.add(row);
  }

  final info = letterhead;

  doc.addPage(
    pw.MultiPage(
      maxPages: kReportPdfMaxPages,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
      textDirection: pw.TextDirection.rtl,
      header: (context) => buildReportPdfHeader(
        letterhead: info,
        title: title,
        metaSection: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pdfDateRangeRow(fromDate: fromDate, toDate: toDate),
          ],
        ),
      ),
      footer: (context) => buildReportPdfFooter(context),
      build: (context) => [
        for (final name in order) ..._detGroup(
          name,
          groups[name]!,
          showTime: showTime,
        ),
      ],
    ),
  );

  return doc.save();
}

/// كتلة خياط واحدة: شريط الاسم + صفوف + مجموع العدد
/// One tailor block: the name band, its rows, and its quantity total.
List<pw.Widget> _detGroup(
  String name,
  List<TailorCutReportRow> rows, {
  required bool showTime,
}) {
  final total = rows.fold<int>(0, (sum, row) => sum + row.qty);

  return [
    pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 6),
      margin: const pw.EdgeInsets.only(top: 8),
      decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBg),
      child: pw.Text(
        pdfArabic('اسم الخياط: $name'),
        style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold),
        textDirection: kPdfShapedTextDirection,
      ),
    ),
    pw.Table(
      border: pw.TableBorder.all(color: ReportPdfColors.border, width: 0.5),
      columnWidths: showTime
          ? const {
              0: pw.FlexColumnWidth(1.6), // العدد
              1: pw.FlexColumnWidth(1.1), // البند
              2: pw.FlexColumnWidth(1.2), // الحالة
              3: pw.FlexColumnWidth(1.5), // تاريخ/وقت التسليم
              4: pw.FlexColumnWidth(1.4), // المورد
              5: pw.FlexColumnWidth(1.1), // تاريخ الفاتورة
              6: pw.FlexColumnWidth(1.2), // اسم الخياط
              7: pw.FlexColumnWidth(1.0), // الفاتورة
              8: pw.FlexColumnWidth(1.4), // رقم الطلب
            }
          : const {
              0: pw.FlexColumnWidth(1.0), // العدد
              1: pw.FlexColumnWidth(1.2), // البند
              2: pw.FlexColumnWidth(1.2), // الحالة
              3: pw.FlexColumnWidth(1.1), // تاريخ التسليم
              4: pw.FlexColumnWidth(1.4), // المورد
              5: pw.FlexColumnWidth(1.1), // تاريخ الفاتورة
              6: pw.FlexColumnWidth(1.2), // اسم الخياط
              7: pw.FlexColumnWidth(1.0), // الفاتورة
              8: pw.FlexColumnWidth(1.4), // رقم الطلب
            },
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBg),
          children: reversedCells([
            pdfTh('العدد'),
            pdfTh('البند'),
            pdfTh('الحالة'),
            pdfTh(showTime ? 'تاريخ التسليم - وقت التسليم' : 'تاريخ التسليم'),
            pdfTh('المورد'),
            pdfTh('تاريخ الفاتورة'),
            pdfTh('اسم الخياط'),
            pdfTh('الفاتورة'),
            pdfTh('رقم الطلب'),
          ]),
        ),
        ...rows.map(
          (row) => pw.TableRow(
            children: reversedCells([
              pdfTd('${row.qty}'),
              pdfTd(row.styleName ?? ''),
              pdfTd(row.statusName ?? ''),
              pdfTd(_deliveryCell(row, showTime)),
              pdfTd(row.custName ?? ''),
              pdfTd(row.billDate ?? ''),
              pdfTd(row.tailorName),
              pdfTd(row.manualBillNo?.toString() ?? ''),
              pdfTd('${row.ohid}'),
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

String _deliveryCell(TailorCutReportRow row, bool showTime) {
  final date = row.deliveryDate ?? '';
  if (!showTime) return date;
  final time = (row.time ?? '').trim();
  return time.isEmpty ? date : '$date - $time';
}

/// خلاص تسليم الخياطين حسب الموديل للجميع (CUTTING_TO_QTY)
/// Quantities per model for every tailor (CUTTING_TO_QTY).
Future<Uint8List> buildTailorToQtyPdf({
  required List<TailorCutQtyRow> rows,
  required String fromDate,
  required String toDate,
  required ReportLetterheadInfo letterhead,
}) => tailorQtyReport(
  rows: rows,
  fromDate: fromDate,
  toDate: toDate,
  title: 'خلاص تسليم للخياطين حسب الموديل',
  singleTailor: false,
  letterhead: letterhead,
);

/// خلاص تسليم لخياط واحد مع توقيع الخياط (CUTTING_TO_QTY_ONE)
/// One tailor's quantities-per-model with the tailor signature box (CUTTING_TO_QTY_ONE).
Future<Uint8List> buildTailorToQtyOnePdf({
  required List<TailorCutQtyRow> rows,
  required String tailorName,
  required String fromDate,
  required String toDate,
  required ReportLetterheadInfo letterhead,
}) => tailorQtyReport(
  rows: rows,
  fromDate: fromDate,
  toDate: toDate,
  title: 'خلاص تسليم لخياط حسب الموديل',
  singleTailor: true,
  tailorName: tailorName,
  letterhead: letterhead,
);

Future<Uint8List> tailorQtyReport({
  required List<TailorCutQtyRow> rows,
  required String fromDate,
  required String toDate,
  required String title,
  required bool singleTailor,
  String? tailorName,
  required ReportLetterheadInfo letterhead,
}) async {
  final theme = await ReportPdfFonts.theme();
  final doc = pw.Document(theme: theme);

  final groups = <String, List<TailorCutQtyRow>>{};
  final order = <String>[];
  for (final row in rows) {
    final key = row.tailorName.isEmpty ? '—' : row.tailorName;
    if (!groups.containsKey(key)) {
      groups[key] = [];
      order.add(key);
    }
    groups[key]!.add(row);
  }

  final info = letterhead;
  final grandTotal = rows.fold<int>(0, (sum, row) => sum + row.qty);

  doc.addPage(
    pw.MultiPage(
      maxPages: kReportPdfMaxPages,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
      textDirection: pw.TextDirection.rtl,
      header: (context) => buildReportPdfHeader(
        letterhead: info,
        title: title,
        metaSection: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            if (singleTailor && tailorName != null)
              pw.Text(
                pdfArabic('الخياط: $tailorName'),
                style: const pw.TextStyle(fontSize: 10),
                textDirection: kPdfShapedTextDirection,
              ),
            pdfDateRangeRow(fromDate: fromDate, toDate: toDate),
          ],
        ),
      ),
      footer: (context) => buildReportPdfFooter(context),
      build: (context) => [
        // القالب القديم جدول ضيق واحد يتوسط الصفحة لكل خياط
        // The legacy template: one narrow centered table per tailor.
        for (final name in order) ..._qtyGroup(name, groups[name]!),
        pw.SizedBox(height: 10),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              pdfArabic('الإجمالي العام: $grandTotal'),
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
              textDirection: kPdfShapedTextDirection,
            ),
          ],
        ),
        if (singleTailor) ...[
          pw.SizedBox(height: 18),
          _tailorSignatureBox(),
        ],
      ],
    ),
  );

  return doc.save();
}

List<pw.Widget> _qtyGroup(String name, List<TailorCutQtyRow> rows) {
  final total = rows.fold<int>(0, (sum, row) => sum + row.qty);

  return [
    pw.Container(
      alignment: pw.Alignment.center,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Container(
            width: 260,
            padding: const pw.EdgeInsets.symmetric(vertical: 3),
            margin: const pw.EdgeInsets.only(top: 8),
            decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBg),
            child: pw.Center(
              child: pw.Text(
                pdfArabic(name),
                style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                textDirection: kPdfShapedTextDirection,
              ),
            ),
          ),
          pw.Container(
            width: 260,
            child: pw.Table(
              border: pw.TableBorder.all(color: ReportPdfColors.border, width: 0.5),
              columnWidths: const {
                0: pw.FlexColumnWidth(1), // العدد
                1: pw.FlexColumnWidth(1.4), // التاريخ
                2: pw.FlexColumnWidth(1.6), // الخياط/الموديل
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBg),
                  children: reversedCells([
                    pdfTh('العدد'),
                    pdfTh('تاريخ'),
                    pdfTh('الموديل'),
                  ]),
                ),
                ...rows.map(
                  (row) => pw.TableRow(
                    children: reversedCells([
                      pdfTd('${row.qty}'),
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
                  ]),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  ];
}

/// مستطيل توقيع الخياط في قالب الخياط الواحد
/// The tailor-signature box of the single-tailor template.
pw.Widget _tailorSignatureBox() {
  return pw.Container(
    width: 220,
    height: 70,
    alignment: pw.Alignment.topCenter,
    padding: const pw.EdgeInsets.only(top: 4),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: ReportPdfColors.border, width: 0.8),
    ),
    child: pw.Text(
      pdfArabic('توقيع الخياط'),
      style: const pw.TextStyle(fontSize: 10),
      textDirection: kPdfShapedTextDirection,
    ),
  );
}
