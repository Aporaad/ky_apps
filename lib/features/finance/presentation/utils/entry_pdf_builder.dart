import 'dart:typed_data';

import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/utils/report_pdf_arabic.dart';
import '../../../../core/utils/report_pdf_fonts.dart';
import '../../../../core/utils/report_pdf_letterhead.dart';
import '../../../../core/utils/report_pdf_page.dart';
import '../../data/models/finance_parse.dart';
import '../../data/models/journal_entry_model.dart';
import '../providers/finance_doc_prefs_provider.dart';
import 'finance_document_layout.dart';
import 'finance_document_tables.dart';

/// يبني PDF القيد كما يظهر على الشاشة: ترويسة الشركة، بطاقة بيانات القيد، جدول السطور
/// بالمجاميع، التفقيط، سطر التدقيق، ثم التوقيعات.
/// Builds the entry PDF exactly as the screen shows it: the company letterhead, the entry's
/// identity band, the lines table with its totals, the amount in words, the audit line and the
/// signature footer.
///
/// ── الجدول يُبنى بترتيب منطقي معكوس الأعمدة لأن `pw.Table` يرسم دائماً يسار→يمين:
///    بدون العكس يظهر «رقم الحساب» في أقصى اليسار بينما الشاشة ترسمه في أقصى اليمين.
/// ── The grid is built in logical order with its cells reversed: `pw.Table` always paints
///    left-to-right, so without the reversal the account number lands at the far left while the
///    screen draws it at the far right.
Future<Uint8List> buildFinanceEntryPdf({
  required ReportLetterheadInfo letterhead,
  required JournalEntryDetail detail,
  FinanceDocPrefs prefs = const FinanceDocPrefs(),
}) async {
  final theme = await ReportPdfFonts.theme();
  final doc = pw.Document(theme: theme);
  final logo = prefs.showLetterhead ? await loadPdfLetterheadLogo(height: 46) : null;
  final title = _entryTitle(detail.summary);
  final meta = financeEntryMeta(detail);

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
                    metaSection: financePdfMetaRow(meta),
                  )
                  : financePdfPlainHeader(title: title, meta: meta),
      footer: (context) => buildReportPdfFooter(context),
      build:
          (context) => [
            pw.SizedBox(height: 6),
            // نفس قائمة الشاشة حرفياً: ما يُرى هو ما يُطبع، بلا نسخة ثانية من الحقول
            // The screen's own field list, verbatim: what is seen is what prints.
            financePdfInfoGrid(meta),
            pw.SizedBox(height: 10),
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
            financePdfTotalsBand(
              leftLabel: 'إجمالي المدين',
              leftValue: detail.totals.debit,
              rightLabel: 'إجمالي الدائن',
              rightValue: detail.totals.credit,
              balanced: detail.totals.isBalanced,
            ),
            pw.SizedBox(height: 8),
            financePdfWordsBox(detail.amountWords),
            pw.SizedBox(height: 8),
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

/// عنوان القيد كما يُطبع: «قيد إقفال» أو «قيد يومية» أو «قيد مؤقت».
/// The printed entry title: closing, journal or temporary.
String _entryTitle(JournalEntrySummary summary) {
  if (!summary.isPosted) return 'قيد يومية مؤقت';
  if (summary.isClosing) return 'قيد إقفال';

  return 'قيد يومية';
}

/// سطور بطاقة القيد التي يشترك فيها كل مخرجات القيد (الشاشة، PDF، ترويسة الطباعة).
/// The entry identity fields every entry output shares (screen, PDF, print header).
///
/// ── ثلاثة حقول في الصف تكتفي بثلاثة أسطر لهذا السبعة؛ الترتيب هو الترتيب الذي
///    يقرؤه المحاسب: تعريف المستند أولاً ثم محتواه.
/// ── Ordered the way an accountant reads a document: what it is first, then what it says.
List<(String, String)> financeEntryMeta(JournalEntryDetail detail) => [
  ('رقم القيد', '${detail.summary.entryNo}'),
  ('التاريخ', financeDisplayDate(detail.summary.date)),
  ('النوع', detail.summary.typeName.isEmpty ? _entryTitle(detail.summary) : detail.summary.typeName),
  ('الحالة', detail.summary.isPosted ? 'مرحل' : 'مؤقت'),
  ('عدد السطور', '${detail.lines.length}'),
  ('المصدر', detail.summary.sourceName.isEmpty ? '—' : detail.summary.sourceName),
  ('البيان', detail.summary.details),
];

/// عنوان القيد للعرض في القوائم والتبويبات.
/// The entry title as used by lists and tabs.
String financeEntryTitle(JournalEntrySummary summary) => _entryTitle(summary);
