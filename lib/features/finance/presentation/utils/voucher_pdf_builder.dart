import 'dart:typed_data';

import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/utils/report_pdf_arabic.dart';
import '../../../../core/utils/report_pdf_fonts.dart';
import '../../../../core/utils/report_pdf_letterhead.dart';
import '../../../../core/utils/report_pdf_page.dart';
import '../../data/models/finance_parse.dart';
import '../../data/models/voucher_model.dart';
import '../../data/repositories/finance_repository.dart';
import '../providers/finance_doc_prefs_provider.dart';
import 'finance_document_layout.dart';
import 'finance_document_tables.dart';

/// يبني PDF السند بقالبين: «سند» كما تُطبع سندات الشركة، و«قيد» بجدول المدين والدائن.
/// Builds the voucher PDF in two templates: the printed voucher form and the journal-style
/// debit/credit table.
///
/// ── القالبان يخرجان من نفس التفاصيل: السند يخاطب المستلم (مبلغ، تفقيط، توقيعات)، والقيد
///    يخاطب المحاسب (حسابات، مدين، دائن، مجاميع). وطلب المستخدم هو من يختار.
/// ── Both templates come from one detail object: the voucher addresses the payee (amount,
///    words, signatures) and the entry addresses the accountant (accounts, debit, credit,
///    totals). Which one is produced is the user's choice.
Future<Uint8List> buildFinanceVoucherPdf({
  required ReportLetterheadInfo letterhead,
  required VoucherDetail detail,
  FinanceDocumentTemplate template = FinanceDocumentTemplate.voucher,
  FinanceDocPrefs prefs = const FinanceDocPrefs(),
}) async {
  final theme = await ReportPdfFonts.theme();
  final doc = pw.Document(theme: theme);
  final logo = prefs.showLetterhead ? await loadPdfLetterheadLogo(height: 46) : null;
  final title = template == FinanceDocumentTemplate.entry
      ? 'قيد ${detail.summary.title}'
      : detail.summary.title;
  final meta = _meta(detail);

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
          (context) =>
              template == FinanceDocumentTemplate.entry
                  ? _entryBody(detail, prefs)
                  : _voucherBody(detail, prefs),
    ),
  );

  return doc.save();
}

/// بيانات السند المشتركة بين القالبين
/// The voucher identity fields shared by both templates.
List<(String, String)> _meta(VoucherDetail detail) => [
  ('رقم السند', '${detail.summary.key.no}/${detail.summary.key.year}'),
  ('التاريخ', financeDisplayDate(detail.summary.date)),
  ('رقم القيد', '${detail.summary.entryNo}'),
  ('العملة', detail.summary.curName.isEmpty ? '—' : detail.summary.curName),
  ('المصرف', detail.summary.key.source == VoucherSource.bank ? 'بنكي' : 'نقدي'),
  ('عدد الحسابات', '${detail.lines.length}'),
];

/// متن قالب السند: المستلم، المبلغ، التفقيط، الحسابات المقابلة، الشيك، التوقيعات
/// The voucher template body: payee, amount, words, counter accounts, cheque and signatures.
List<pw.Widget> _voucherBody(VoucherDetail detail, FinanceDocPrefs prefs) {
  final receipt = detail.summary.key.direction == VoucherDirection.receipt;
  final payee = detail.summary.accName.isEmpty ? '—' : detail.summary.accName;
  final box = detail.box?.accName ?? '—';

  return [
    pw.SizedBox(height: 6),
    financePdfInfoGrid([
      ('رقم السند', '${detail.summary.key.no}'),
      ('السنة', '${detail.summary.key.year}'),
      ('التاريخ', financeDisplayDate(detail.summary.date)),
      ('العملة', detail.summary.curName.isEmpty ? '—' : detail.summary.curName),
      ('سعر الصرف', financeNumber(detail.curPrice)),
      ('الصندوق / البنك', box),
    ]),
    pw.SizedBox(height: 10),
    /* المستلم: صيغة القبض «استلمنا من» وصيغة الصرف «صُرف إلى» — مأخوذة من السند المطبوع */
    // The payee: receipts say «استلمنا من», payments say «صُرف إلى» — as the printed voucher does.
    pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: ReportPdfColors.border, width: 0.5),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            pdfArabic(receipt ? 'استلمنا من السيد / السادة' : 'صُرف إلى السيد / السادة'),
            style: const pw.TextStyle(
              fontSize: 7.5,
              color: ReportPdfColors.subtleText,
            ),
            textDirection: kPdfShapedTextDirection,
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            pdfArabic(
              '${detail.summary.accNo == null ? '' : '${detail.summary.accNo} — '}$payee',
            ),
            style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold),
            textDirection: kPdfShapedTextDirection,
          ),
          if (detail.summary.custNo != null) ...[
            pw.SizedBox(height: 2),
            pw.Text(
              pdfArabic('رقم العميل: ${detail.summary.custNo}'),
              style: const pw.TextStyle(fontSize: 7.5),
              textDirection: kPdfShapedTextDirection,
            ),
          ],
          if (detail.telNo != null && detail.telNo!.isNotEmpty) ...[
            pw.SizedBox(height: 2),
            pw.Text(
              pdfArabic('الهاتف: ${detail.telNo}'),
              style: const pw.TextStyle(fontSize: 7.5),
              textDirection: kPdfShapedTextDirection,
            ),
          ],
        ],
      ),
    ),
    pw.SizedBox(height: 8),
    financePdfWordsBox(detail.amountWords),
    pw.SizedBox(height: 8),
    pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: ReportPdfColors.headerBg, width: 1),
        color: ReportPdfColors.rowStripe,
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            pdfArabic('المبلغ'),
            style: const pw.TextStyle(fontSize: 9),
            textDirection: kPdfShapedTextDirection,
          ),
          pw.Text(
            pdfArabic(
              '${financeNumber(detail.summary.amount)}'
              '${detail.summary.curName.isEmpty ? '' : ' ${detail.summary.curName}'}',
            ),
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            textDirection: kPdfShapedTextDirection,
          ),
        ],
      ),
    ),
    pw.SizedBox(height: 8),
    if (detail.lines.isNotEmpty)
      financePdfLinesTable(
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
      ),
    if (detail.summary.key.source == VoucherSource.bank) ...[
      pw.SizedBox(height: 8),
      financePdfInfoGrid([
        ('البنك', detail.summary.bankName ?? '—'),
        ('رقم الحوالة / الشيك', detail.summary.cheqNo ?? '—'),
        ('تاريخ الشيك', financeDisplayDate(detail.cheqDate)),
        ('نوع الشيك', detail.cheqType == 2 ? 'شيك' : 'حوالة / إشعار'),
        ('الاسم في الشيك', detail.nameInCheq ?? '—'),
      ]),
    ],
    if (prefs.showSignatures) ...[
      pw.SizedBox(height: 14),
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          financePdfSignatureSlot('توقيع المستلم'),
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
  ];
}

/// متن قالب القيد: نفسه جدول القيد المرحل — مدين ودائن ومجاميع وتفقيط وتوقيعات
/// The entry template body: the posted entry's own table — debit, credit, totals, words and
/// signatures.
List<pw.Widget> _entryBody(VoucherDetail detail, FinanceDocPrefs prefs) {
  final lines = detail.entryLines;

  return [
    pw.SizedBox(height: 6),
    financePdfInfoGrid([
      ('رقم القيد', '${detail.summary.entryNo}'),
      ('التاريخ', financeDisplayDate(detail.summary.date)),
      ('النوع', detail.summary.title),
      ('العملة', detail.summary.curName.isEmpty ? '—' : detail.summary.curName),
      ('المصرف', detail.summary.key.source == VoucherSource.bank ? 'بنكي' : 'نقدي'),
      ('عدد السطور', '${lines.length}'),
    ]),
    pw.SizedBox(height: 10),
    financePdfLinesTable(
      table: FinanceDocumentTable.entry(
        lines,
        subDetails: prefs.showSubDetails,
      ),
      totals: (
        debit: detail.totals.debit,
        credit: detail.totals.credit,
        localDebit: lines.fold<double>(0, (sum, line) => sum + line.localDebit),
        localCredit: lines.fold<double>(0, (sum, line) => sum + line.localCredit),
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
    financePdfWordsBox(
      detail.amountWords,
      label: 'مبلغ السند كتابةً',
    ),
    if (prefs.showSignatures) ...[
      pw.SizedBox(height: 14),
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
  ];
}
