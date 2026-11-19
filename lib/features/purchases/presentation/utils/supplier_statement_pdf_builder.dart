import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/utils/report_pdf_arabic.dart';
import '../../../../core/utils/report_pdf_fonts.dart';
import '../../../../core/utils/report_pdf_letterhead.dart';
import '../../../../core/utils/report_pdf_page.dart';
import '../../data/models/purchase_parse.dart';
import '../../data/models/purchase_supplier_models.dart';

/// يبني PDF كشف حساب المورد — نفس هيئة كشوف العملاء والحسابات.
/// Builds the supplier statement PDF — the same body as the customer and account statements.
///
/// ── الرصيد سالباً يعني دائناً للمورد، ويُطبع بإشارته لا بقيمته المطلقة: قلب الإشارة يقلب
///    معنى الكشف رأساً على عقب.
/// ── A negative balance means the supplier is owed; it prints with its sign, never as an
///    absolute value, because flipping it inverts the statement's meaning.
Future<Uint8List> buildSupplierStatementPdf({
  required ReportLetterheadInfo letterhead,
  required SupplierStatement statement,
  String? printedBy,
  String? fromDate,
  String? toDate,
}) async {
  final theme = await ReportPdfFonts.theme();
  final doc = pw.Document(theme: theme);
  final logo = await loadPdfLetterheadLogo(height: 46);
  final name = statement.supplier?.name ?? 'مورد';
  final title = 'كشف حساب المورد: $name';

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
        metaSection: pdfDateRangeRow(
          fromDate: fromDate,
          toDate: toDate,
          // اسم الطابع في التذييل الرسمي وحده — لا تكرار في الشريط العلوي.
          // The printer's name lives in the official footer only — never duplicated above.
        ),
      ),
      footer: (context) => buildReportPdfFooter(context, currency: 'عملة ${statement.curNo}'),
      build: (context) => [
        _summary(statement),
        pw.SizedBox(height: 8),
        _table(statement),
        pw.SizedBox(height: 10),
        pdfSignatures(),
      ],
    ),
  );

  return doc.save();
}

pw.Widget _summary(SupplierStatement statement) {
  pw.Widget cell(String label, String value, {bool highlight = false}) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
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
              style: const pw.TextStyle(fontSize: 7, color: ReportPdfColors.subtleText),
              textDirection: kPdfShapedTextDirection,
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              pdfArabic(value),
              style: pw.TextStyle(
                fontSize: 9.5,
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
    padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: ReportPdfColors.border, width: 0.5),
      borderRadius: pw.BorderRadius.circular(3),
      color: ReportPdfColors.rowStripe,
    ),
    child: pw.Column(
      children: [
        pw.Row(
          children: [
            cell('الحساب المالي', statement.accNo?.toString() ?? '—'),
            cell('الرصيد الافتتاحي', purchaseNumber(statement.openingBalance)),
            cell('مدين الفترة', purchaseNumber(statement.totalDebit)),
            cell('دائن الفترة', purchaseNumber(statement.totalCredit)),
            cell('الرصيد الختامي', purchaseNumber(statement.closingBalance), highlight: true),
          ],
        ),
        if (statement.sharedAccount) ...[
          pw.SizedBox(height: 3),
          pw.Text(
            pdfArabic('تنبيه: الحساب مشترك مع مورد آخر، فالحركات تخص الاثنين ولا تُفصل في هذه القاعدة.'),
            style: const pw.TextStyle(fontSize: 7, color: ReportPdfColors.dangerRed),
            textDirection: kPdfShapedTextDirection,
          ),
        ],
      ],
    ),
  );
}

pw.Widget _table(SupplierStatement statement) {
  final rows = <pw.TableRow>[
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: ReportPdfColors.headerBg),
      children: reversedCells([
        pdfTh('السند'),
        pdfTh('النوع'),
        pdfTh('التأريخ'),
        pdfTh('البيان'),
        pdfTh('مدين'),
        pdfTh('دائن'),
        pdfTh('الرصيد'),
      ]),
    ),
  ];

  for (var i = 0; i < statement.rows.length; i++) {
    final row = statement.rows[i];

    rows.add(
      pw.TableRow(
        decoration: pw.BoxDecoration(color: i.isOdd ? ReportPdfColors.rowStripe : null),
        children: reversedCells([
          pdfTd(row.entryNo?.toString() ?? '—', fontSize: 7.5),
          pdfTd(row.typeName ?? '—', align: pw.TextAlign.right, fontSize: 7.5),
          pdfTd(row.date ?? '—', fontSize: 7.5),
          pdfTd(row.details ?? '—', align: pw.TextAlign.right, fontSize: 7),
          pdfTd(row.debit == 0 ? '' : purchaseNumber(row.debit)),
          pdfTd(row.credit == 0 ? '' : purchaseNumber(row.credit)),
          pdfTd(purchaseNumber(row.balance), bold: true, fontSize: 7.5),
        ]),
      ),
    );
  }

  return pw.Table(
    border: pw.TableBorder.all(color: ReportPdfColors.border, width: 0.4),
    columnWidths: const {
      0: pw.FlexColumnWidth(1.1),
      1: pw.FlexColumnWidth(1.5),
      2: pw.FlexColumnWidth(1.1),
      3: pw.FlexColumnWidth(3.6),
      4: pw.FlexColumnWidth(1.2),
      5: pw.FlexColumnWidth(1.2),
      6: pw.FlexColumnWidth(1.3),
    },
    children: rows,
  );
}
