import 'dart:typed_data';

import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/utils/report_pdf_arabic.dart';
import '../../../../core/utils/report_pdf_fonts.dart';
import '../../../../core/utils/report_pdf_letterhead.dart';
import '../../../../core/utils/report_pdf_page.dart';
import '../../data/models/finance_parse.dart';
import '../../data/models/journal_entry_model.dart';
import '../../data/models/voucher_model.dart';
import '../providers/finance_doc_prefs_provider.dart';
import 'finance_document_layout.dart';
import 'finance_document_tables.dart';

/// طباعة قائمة القيود أو السندات ككشف رسمي: الترويسة، وصف الفلاتر، الجدول، ثم التوقيعات.
/// Prints an entries or vouchers list as an official register: letterhead, the filter caption,
/// the table, then the signatures.
///
/// ── الكشف يُطبع من كل الصفحات لا من البطاقات الظاهرة: القائمة تُحمَّل صفحةً صفحة على
///    الشاشة، والكشف الذي يتوقف عند ما رآه المستخدم يكذب على من يوقّعه.
/// ── The register prints every page, not the visible cards: the list pages on screen, and a
///    register that stops at what the user happened to scroll to lies to whoever signs it.
Future<Uint8List> buildFinanceEntriesListPdf({
  required ReportLetterheadInfo letterhead,
  required List<JournalEntrySummary> entries,
  required String title,
  String? caption,
  FinanceDocPrefs prefs = const FinanceDocPrefs(),
}) => _buildList(
  letterhead: letterhead,
  title: title,
  caption: caption,
  prefs: prefs,
  table: FinanceDocumentTable.entries(entries),
  totals: (
    count: '${entries.length} قيد',
    amount: entries.fold<double>(0, (sum, entry) => sum + entry.total),
  ),
);

/// الكشف نفسه لقائمة السندات
/// The same register for a vouchers list.
Future<Uint8List> buildFinanceVouchersListPdf({
  required ReportLetterheadInfo letterhead,
  required List<VoucherSummary> vouchers,
  required String title,
  String? caption,
  FinanceDocPrefs prefs = const FinanceDocPrefs(),
}) => _buildList(
  letterhead: letterhead,
  title: title,
  caption: caption,
  prefs: prefs,
  table: FinanceDocumentTable.vouchers(vouchers),
  totals: (
    count: '${vouchers.length} سند',
    amount: vouchers.fold<double>(0, (sum, voucher) => sum + voucher.amount),
  ),
);

Future<Uint8List> _buildList({
  required ReportLetterheadInfo letterhead,
  required String title,
  required String? caption,
  required FinanceDocPrefs prefs,
  required FinanceDocumentTable table,
  required ({String count, double amount}) totals,
}) async {
  final theme = await ReportPdfFonts.theme();
  final doc = pw.Document(theme: theme);
  final logo = prefs.showLetterhead ? await loadPdfLetterheadLogo(height: 46) : null;

  // صف المجاميع يُبنى بعنوان كل عمود: العدد تحت اسم الحساب/البيان والمبلغ تحت عموده
  // The totals row is built from each column's caption: the count under the description and the
  // amount under its own money column.
  final totalsRow = <String>[
    for (final (index, column) in table.columns.indexed)
      switch (column.label) {
        'البيان' => totals.count,
        'الإجمالي المحلي' || 'المبلغ' => financeNumber(totals.amount),
        _ => index == 0 ? 'المجموع' : '',
      },
  ];

  doc.addPage(
    pw.MultiPage(
      maxPages: kReportPdfMaxPages,
      pageFormat: financePdfFormat(prefs),
      margin: const pw.EdgeInsets.all(24),
      textDirection: pw.TextDirection.rtl,
      header:
          (context) =>
              prefs.showLetterhead
                  ? buildReportPdfHeader(
                    letterhead: letterhead,
                    title: title,
                    logo: logo,
                    metaSection: financePdfMetaRow([
                      ('عدد السجلات', totals.count),
                      if (caption != null && caption.isNotEmpty) ('النطاق', caption),
                      ('تاريخ الطباعة', financeDisplayDate(DateTime.now())),
                    ]),
                  )
                  : financePdfPlainHeader(
                    title: title,
                    meta: [
                      ('عدد السجلات', totals.count),
                      if (caption != null && caption.isNotEmpty) ('النطاق', caption),
                    ],
                  ),
      footer: (context) => buildReportPdfFooter(context),
      build:
          (context) => [
            pw.SizedBox(height: 6),
            financePdfTable(
              table: table,
              fontSize: prefs.fontSize,
              totalsRow: totalsRow,
            ),
            pw.SizedBox(height: 8),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  pdfArabic('عدد السجلات: ${totals.count}'),
                  style: const pw.TextStyle(fontSize: 8.5),
                  textDirection: kPdfShapedTextDirection,
                ),
                pw.Text(
                  pdfArabic('إجمالي المبالغ: ${financeNumber(totals.amount)}'),
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                  ),
                  textDirection: kPdfShapedTextDirection,
                ),
              ],
            ),
            if (prefs.showSignatures) ...[
              pw.SizedBox(height: 12),
              pdfSignatures(),
            ],
          ],
    ),
  );

  return doc.save();
}
