import 'dart:typed_data';

import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/utils/report_pdf_arabic.dart';
import '../../../../core/utils/report_pdf_fonts.dart';
import '../../../../core/utils/report_pdf_invoice.dart';
import '../../../../core/utils/report_pdf_letterhead.dart';
import '../../../../core/utils/report_pdf_page.dart';
import '../../data/models/journal_entry_model.dart';
import '../providers/finance_doc_prefs_provider.dart';
import 'finance_document_fields.dart';
import 'finance_document_layout.dart';
import 'finance_document_tables.dart';

/// يبني PDF القيد كما تعرضه الشاشة تماماً: عنوان وشريط تعريف، أقسام حقول بلا مربعات،
/// جدول سطور بمجاميعه، قسم «المبلغ والتفقيط»، سطر التدقيق، ثم التوقيعات.
/// Builds the entry PDF exactly as the screen shows it: a title with its identity strip,
/// box-free field sections, the lines table with its totals, the merged
/// «amount and words» section, the audit line and the signatures.
///
/// ── المصدر الوحيد للحقول هو `finance_document_fields.dart`: ما يُضاف للقيد يُضاف
///    للشاشة والطباعة والـ Excel معاً، فلا يتأخر أحد المخرجات عن الآخر.
/// ── The field model is the single source: a field added to the entry appears on the screen,
///    in the PDF and in the Excel at the same time, so no output ever lags behind another.
///
/// ── رقم القيد في العنوان والتاريخ والحالة والمصدر في شريط التعريف — لا تُعاد داخل
///    الأقسام، ولا مربع حول أي حقل، والاتجاه من اليمين إلى اليسار.
/// ── The entry number is in the title and the date/state/source in the identity strip, so the
///    sections never repeat them; no field is framed, and everything reads right-to-left.
Future<Uint8List> buildFinanceEntryPdf({
  required ReportLetterheadInfo letterhead,
  required JournalEntryDetail detail,
  FinanceDocPrefs prefs = const FinanceDocPrefs(),
}) async {
  final theme = await ReportPdfFonts.theme();
  final doc = pw.Document(theme: theme);
  final logo = prefs.showLetterhead
      ? await loadPdfLetterheadLogo(height: 46)
      : null;
  final title = financeEntryDocumentTitle(detail.summary);
  final identity = financeIdentityText(financeEntryIdentity(detail));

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
                    metaSection: invoiceMetaRow(rightText: identity),
                  )
                  : financePdfPlainHeader(title: title, identity: identity),
      footer: (context) => buildReportPdfFooter(context),
      build:
          (context) => [
            pw.SizedBox(height: 6),
            financePdfSections(financeEntrySections(detail)),
            pw.SizedBox(height: 8),
            financePdfLinesTable(
              table: FinanceDocumentTable.entry(
                detail.lines,
                subDetails: prefs.showSubDetails,
              ),
              totals: (
                debit: detail.totals.debit,
                credit: detail.totals.credit,
                localDebit: detail.lines.fold<double>(
                  0,
                  (sum, line) => sum + line.localDebit,
                ),
                localCredit: detail.lines.fold<double>(
                  0,
                  (sum, line) => sum + line.localCredit,
                ),
              ),
              fontSize: prefs.fontSize,
            ),
            pw.SizedBox(height: 8),
            // المبلغ ومجاميعه وتفقيطه في قسم واحد بعد الجدول — لا شريط مجاميع منفصل
            // Figures, totals and words in one section after the table — no separate strip.
            financePdfSections([financeEntryAmountSection(detail)]),
            pw.SizedBox(height: 6),
            financePdfAuditLine(detail.audit),
            if (prefs.showSignatures) ...[
              pw.SizedBox(height: 10),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  financePdfSignatureSlot('توقيع المحاسب'),
                  financePdfSignatureSlot('توقيع أمين الصندوق'),
                  financePdfSignatureSlot('توقيع المدير'),
                ],
              ),
              pw.SizedBox(height: 10),
              pw.Center(
                child: pw.Text(
                  pdfArabic(pdfIssueLine()),
                  style: const pw.TextStyle(
                    fontSize: 7,
                    color: ReportPdfColors.subtleText,
                  ),
                  textDirection: kPdfShapedTextDirection,
                  textAlign: pw.TextAlign.center,
                ),
              ),
            ],
          ],
    ),
  );

  return doc.save();
}
