import 'dart:typed_data';

import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/utils/report_pdf_arabic.dart';
import '../../../../core/utils/report_pdf_fonts.dart';
import '../../../../core/utils/report_pdf_invoice.dart';
import '../../../../core/utils/report_pdf_letterhead.dart';
import '../../../../core/utils/report_pdf_page.dart';
import '../../data/models/voucher_model.dart';
import '../../data/repositories/finance_repository.dart';
import '../providers/finance_doc_prefs_provider.dart';
import 'finance_document_fields.dart';
import 'finance_document_layout.dart';
import 'finance_document_tables.dart';

/// يبني PDF السند بقالبين: «سند» كما تُطبع سندات الشركة، و«قيد» بجدول المدين والدائن.
/// Builds the voucher PDF in two templates: the printed voucher form and the journal-style
/// debit/credit table.
///
/// ── القالبان يخرجان من نفس نموذج الحقول الذي تعرضه الشاشة: قسم الطرف (أو الحساب
///    المقابل في قالب القيد)، ثم جدول السطور، ثم قسم «المبلغ والتفقيط». لا مربعات
///    حول أي حقل، ولا تكرار لرقم السند أو تاريخه أو رقم قيده، والاتجاه يميناً→يساراً.
/// ── Both templates come from the very field model the screen draws: the party section (or
///    the counter account in the entry form), the lines table, then the merged «amount and
///    words» section. No field is framed, the number/date/entry never repeat, and everything
///    reads right-to-left.
Future<Uint8List> buildFinanceVoucherPdf({
  required ReportLetterheadInfo letterhead,
  required VoucherDetail detail,
  FinanceDocumentTemplate template = FinanceDocumentTemplate.voucher,
  FinanceDocPrefs prefs = const FinanceDocPrefs(),
}) async {
  final theme = await ReportPdfFonts.theme();
  final doc = pw.Document(theme: theme);
  final logo = prefs.showLetterhead
      ? await loadPdfLetterheadLogo(height: 46)
      : null;
  final entry = template == FinanceDocumentTemplate.entry;
  final title =
      entry
          ? 'قيد ${financeVoucherDocumentTitle(detail.summary)}'
          : financeVoucherDocumentTitle(detail.summary);
  final identity = financeIdentityText(financeVoucherIdentity(detail, template));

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
            financePdfSections(financeVoucherSections(detail, template)),
            pw.SizedBox(height: 8),
            _linesTable(detail, prefs, entry: entry),
            pw.SizedBox(height: 8),
            // المبلغ وعملته وتفقيطه في قسم واحد بعد الجدول
            // The figure, its currency and its words share one section after the table.
            financePdfSections([financeVoucherAmountSection(detail, template)]),
            if (entry) ...[
              pw.SizedBox(height: 6),
              financePdfAuditLine(detail.audit),
            ],
            if (prefs.showSignatures) ...[
              pw.SizedBox(height: 12),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  // قالب السند يُوقَّع من المستلم، وقالب القيد من المحاسب
                  // The voucher is signed by the payee; the entry form by the accountant.
                  financePdfSignatureSlot(
                    entry ? 'توقيع المحاسب' : 'توقيع المستلم',
                  ),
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

/// جدول السطور: أطراف السند في قالب السند، وبنود القيد في قالب القيد
/// The lines table: the voucher's counterparties in the voucher form, its journal lines in
/// the entry form.
pw.Widget _linesTable(
  VoucherDetail detail,
  FinanceDocPrefs prefs, {
  required bool entry,
}) {
  if (entry) {
    return financePdfLinesTable(
      table: FinanceDocumentTable.entry(
        detail.entryLines,
        subDetails: prefs.showSubDetails,
      ),
      totals: (
        debit: detail.totals.debit,
        credit: detail.totals.credit,
        localDebit: detail.entryLines.fold<double>(
          0,
          (sum, line) => sum + line.localDebit,
        ),
        localCredit: detail.entryLines.fold<double>(
          0,
          (sum, line) => sum + line.localCredit,
        ),
      ),
      fontSize: prefs.fontSize,
    );
  }

  if (detail.lines.isEmpty) return pw.SizedBox();

  return financePdfLinesTable(
    table: FinanceDocumentTable.voucher(
      detail.lines,
      subDetails: prefs.showSubDetails,
    ),
    totals: (
      debit: detail.summary.amount,
      credit: detail.summary.amount,
      localDebit: detail.summary.amount,
      localCredit: detail.summary.amount,
    ),
    fontSize: prefs.fontSize,
    totalsLabel: 'إجمالي المبلغ',
  );
}
