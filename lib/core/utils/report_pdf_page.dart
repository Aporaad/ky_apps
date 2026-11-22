import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'report_letterhead_info.dart';
import 'report_pdf_arabic.dart';
import 'report_pdf_letterhead.dart';
import 'report_print_identity.dart';

/// وحدة الترويسة والتذييل الموحّدة لكل تقارير PDF — تُستهلك من كل مولّدات PDF
/// (كشف حساب مالي، ميزان مراجعة، كشف عميل، كشف عامل) لضمان توحيد الشكل
/// ومنع تكرار الكود.
///
/// Unified PDF report header/footer module — consumed by every PDF builder
/// (account statement, group trial balance, customer statement, worker statement)
/// to guarantee a consistent look and DRY code across all reports.
///
/// RTL Table columns note: `pw.Table` always lays children left→right regardless
/// of the page textDirection. Arabic reports must REVERSE their column lists so that
/// the first logical column (السند) appears at the RIGHT edge (matching the on-screen
/// Flutter `Table` which IS RTL-aware). Use [reversedCells] helper below.

// ─── ألوان التقارير الموحّدة / Unified report colors ───────────────────────────
class ReportPdfColors {
  static const PdfColor headerBg = PdfColor.fromInt(0xFFD4A853);
  // خلفية فاتحة لعناوين الأقسام ورؤوس جداول الفواتير — تعادل لون التطبيق الثانوي الفاتح
  // (primary ≈ 10% على الأبيض) المستخدم حالياً في رأس جدول سطور فاتورة المبيعات على الشاشة.
  // A light ground for invoice section titles & table headers — the on-screen sales items-table
  // header tint (primary at ~10% over white). Kept separate from the gold `headerBg` so the
  // account/finance reports retain their original gold header.
  static const PdfColor headerBgSoft = PdfColor.fromInt(0xFFF2EBE7);
  static const PdfColor border = PdfColor.fromInt(0xFF4B5563);
  static const PdfColor subtleText = PdfColor.fromInt(0xFF6B7280);
  static const PdfColor rowStripe = PdfColor.fromInt(0xFFF9FAFB);
  static const PdfColor accentBlue = PdfColor.fromInt(0xFF0369A1);
  static const PdfColor dangerRed = PdfColor.fromInt(0xFFDC2626);
}

// ─── سقف صفحات مستند PDF / PDF document page ceiling ────────────────────────────

/// سقف صفحات `pw.MultiPage` لكل تقارير التطبيق.
///
/// القيمة الافتراضية في حزمة `pdf` هي **20** صفحة، وهي ليست سقفاً للمستند بل سقفٌ
/// لامتداد **العنصر الواحد** القابل للامتداد (`pw.Table` مثلاً). أي جدول يتجاوز
/// عشرين صفحة كان يُسقط التوليد كاملاً بـ`TooManyPagesException`، فلا تُطبَع ولا
/// تُصدَّر أي صفحة على الإطلاق — وهذا هو عطل «التقرير الكبير لا يُطبَع».
///
/// ‏20 000 صفحة ≈ 700 ألف سطر حركة (نحو 35 سطراً في صفحة A4)، أي ما يزيد على أي
/// دفتر أستاذ فعلي بمرات، ويبقى مع ذلك حدًّا يمنع دوراناً لا نهائياً عند خللٍ ما.
///
/// `pw.MultiPage` ships with a default `maxPages` of **20**, and that is not a
/// document ceiling: it is the ceiling on how far a *single* spanning widget (a
/// `pw.Table`, for instance) may run. Every table longer than twenty pages aborted
/// generation entirely with `TooManyPagesException`, so nothing at all was printed
/// or exported — the "large report won't print" defect.
///
/// 20 000 pages ≈ 700 000 movement rows (~35 rows per A4 sheet): orders of
/// magnitude beyond any real ledger, yet still a bound that stops a runaway
/// layout bug from looping forever.
const int kReportPdfMaxPages = 20000;

// ─── الترويسة الموحّدة / Unified header ─────────────────────────────────────────

/// يبني ترويسة صفحة PDF موحّدة: شريط ثلاثي الأعمدة (عربي/شعار/إنجليزي) + عنوان
/// التقرير + صف معلومات خاص بالتقرير (يُمرَّر من المستدعي) + حد سفلي.
/// Builds the unified PDF page header: three-column letterhead band (Arabic/logo/English)
/// + report title + a report-specific meta row (supplied by the caller) + bottom border.
pw.Widget buildReportPdfHeader({
  required ReportLetterheadInfo letterhead,
  required String title,
  required pw.Widget metaSection,
  pw.Widget? logo,
}) {
  return pw.Container(
    margin: const pw.EdgeInsets.only(bottom: 8),
    padding: const pw.EdgeInsets.only(bottom: 6),
    decoration: const pw.BoxDecoration(
      border: pw.Border(
        bottom: pw.BorderSide(width: 1, color: ReportPdfColors.border),
      ),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        // الشريط الثلاثي الأعمدة / Three-column branding band
        reportPdfLetterheadBranding(letterhead, logo: logo),
        pw.SizedBox(height: 6),
        // عنوان التقرير / Report title
        pw.Text(
          pdfArabic(title),
          style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold),
          // النص مُشكَّل مسبقاً بترتيب مرئي → يُعرض ltr حتى لا يعيد المحرك ترتيبه
          textDirection: kPdfShapedTextDirection,
        ),
        pw.SizedBox(height: 4),
        // صف المعلومات الخاص بالتقرير / Report-specific meta
        metaSection,
      ],
    ),
  );
}

// ─── التذييل الموحّد / Unified footer ────────────────────────────────────────────

/// يبني تذييل صفحة PDF موحّد: اسم العملة (اختياري) + ترقيم الصفحات.
/// Builds the unified PDF page footer: currency label (optional) + page numbering.
pw.Widget buildReportPdfFooter(pw.Context context, {String? currency}) {
  return pw.Container(
    alignment: pw.Alignment.center,
    margin: const pw.EdgeInsets.only(top: 6),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          pdfArabic(
              currency != null && currency.isNotEmpty ? 'العملة: $currency' : ''),
          style: const pw.TextStyle(fontSize: 7),
          textDirection: kPdfShapedTextDirection,
        ),
        pw.Text(
          pdfArabic('صفحة ${context.pageNumber} من ${context.pagesCount}'),
          style: const pw.TextStyle(fontSize: 7),
          textDirection: kPdfShapedTextDirection,
        ),
      ],
    ),
  );
}

// ─── مساعد عكس أعمدة الجدول / RTL column reversal helper ────────────────────────

/// يعكس ترتيب قائمة خلايا الصف لأن `pw.Table` يرسم دائماً يسار→يمين بغض النظر
/// عن اتجاه الصفحة. التقارير العربية تحتاج العمود الأول (السند) في أقصى اليمين.
/// Reverses the cell list because `pw.Table` always draws children left→right
/// regardless of page textDirection. Arabic reports need the first logical column
/// (السند) at the RIGHT edge.
List<pw.Widget> reversedCells(List<pw.Widget> cells) => cells.reversed.toList();

/// يعكس خرائط عروض الأعمدة بنفس عكس الخلايا: العمود المنطقي الأول (أقصى اليمين)
/// يأخذ عرضه الصحيح، لا عرض العمود الأخير. بدون هذا كان عمود «#» يأخذ عرض
/// «المعادل» فينضغط الأخير وتلتف كلمته.
/// Reverses the column-width map together with the cell list, so the first logical
/// column (the rightmost) keeps its own width instead of inheriting the last column's.
/// Without it «#» took the wide «المعادل» slot and the latter wrapped mid-word.
Map<int, pw.TableColumnWidth> reversedColumnWidths(
  List<pw.TableColumnWidth> widths,
) {
  final count = widths.length;
  return {
    for (var i = 0; i < count; i++) count - 1 - i: widths[i],
  };
}

// ─── مساعدات خلية الجدول المشتركة / Shared table cell helpers ───────────────────

/// رأس عمود موحد / Unified table header cell
///
/// `padding` اختياري: جداول القيود والسندات تحتاج خانة أوسع ليقرأ المحاسب الرقم بوضوح،
/// وإبقاء القيم القديمة افتراضياً يعني أن أي تقرير قائم لا يتغيّر شكله.
pw.Widget pdfTh(
  String text, {
  double fontSize = 9.2,
  pw.EdgeInsets? padding,
}) {
  return pw.Padding(
    padding: padding ??
        const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 2),
    child: pw.Center(
      child: pw.Text(
        pdfArabic(text),
        // سطر واحد دائماً: لا ينقسم رأس الجدول إلى سطرين مهما ضاق العمود.
        // Always one line: a table header never splits into two rows under a narrow column.
        softWrap: false,
        maxLines: 1,
        style: pw.TextStyle(fontSize: fontSize, fontWeight: pw.FontWeight.bold),
        textDirection: kPdfShapedTextDirection,
        textAlign: pw.TextAlign.center,
      ),
    ),
  );
}

/// خلية بيانات موحّدة / Unified table data cell
pw.Widget pdfTd(
  String text, {
  double fontSize = 8.4,
  bool bold = false,
  PdfColor? color,
  pw.TextAlign align = pw.TextAlign.center,
  pw.EdgeInsets? padding,
}) {
  return pw.Padding(
    padding: padding ??
        const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 2),
    child: text.isEmpty
        ? pw.SizedBox()
        : pw.Text(
            pdfArabic(text),
            style: pw.TextStyle(
              fontSize: fontSize,
              // ارتفاع سطر أوسع: الحروف العربية ذات النقاط والذيل لا تُقصّ رأسياً.
              // A roomier line height so Arabic dots and descenders are never clipped.
              lineSpacing: 1.6,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: color ?? PdfColors.black,
            ),
            textDirection: kPdfShapedTextDirection,
            textAlign: align,
          ),
  );
}

// ─── صف التواريخ المشترك / Shared date-range meta row ───────────────────────────

/// يبني صف "من تاريخ ... إلى تاريخ" مع خيار نص إضافي على اليسار (توقيت/مرجع).
/// Builds the "from date ... to date" row with an optional left-side note.
pw.Widget pdfDateRangeRow({
  required String? fromDate,
  required String? toDate,
  String? rightNote,
}) {
  // الفترة قد تكون من طرف واحد (من تاريخ فقط أو إلى تاريخ فقط) — كانت تُطبع عندها
  // «كل الحركات» فتُخفي أن هناك فلتراً مطبَّقاً على التقرير.
  // A one-sided period must still be printed: the old code labelled it
  // «كل الحركات», hiding the fact that the report was filtered.
  final periodLabel = fromDate != null && toDate != null
      ? 'من تاريخ: $fromDate   إلى تاريخ: $toDate'
      : fromDate != null
      ? 'من تاريخ: $fromDate'
      : toDate != null
      ? 'إلى تاريخ: $toDate'
      : 'كل الحركات (بدون تحديد فترة)';

  return pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      pw.Text(
        pdfArabic(periodLabel),
        style: const pw.TextStyle(fontSize: 9),
        textDirection: kPdfShapedTextDirection,
      ),
      if (rightNote != null)
        pw.Text(
          pdfArabic(rightNote),
          style: const pw.TextStyle(
              fontSize: 8, color: ReportPdfColors.subtleText),
          textDirection: kPdfShapedTextDirection,
        ),
    ],
  );
}

// ─── التوقيعات المشتركة / Shared signature slots ────────────────────────────────

/// ثلاثة خانات توقيعة + سطر إخلاء مسؤولية 15 يوماً.
/// Three signature slots + the 15-day review notice line.
///
/// ── `keeper` هو خانة الوسط: «توقيع أمين المخزن» في تقارير المخازن و«توقيع أمين الصندوق»
///    في الحسابات والأقسام الأخرى — والقيمة الافتراضية هي الأصل فلا تتغيّر بقية التقارير.
/// ── `keeper` is the middle slot: the storekeeper's in stores reports and the cashier's in
///    accounts and the rest — its default is the original, so every other report stays as is.
pw.Widget pdfSignatures({String keeper = 'توقيع أمين الصندوق'}) {
  return pw.Column(
    children: [
      pw.SizedBox(height: 20),
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          _signatureSlot('توقيع المحاسب'),
          _signatureSlot(keeper),
          _signatureSlot('توقيع المدير'),
        ],
      ),
      pw.SizedBox(height: 12),
      pw.Center(
        child: pw.Text(
          pdfArabic(
              'يجب مراجعة هذا الكشف خلال 15 يوماً من تاريخ إصداره، وما بعد ذلك يُعتبر معتمداً.'),
          style: const pw.TextStyle(
              fontSize: 7.5, color: ReportPdfColors.subtleText),
          textDirection: kPdfShapedTextDirection,
          textAlign: pw.TextAlign.center,
        ),
      ),
      // سطر الإصدار: الوقت + نسبة الطبع للمستخدم الحالي — نفس نص الشاشة حرفياً
      // Issue line: the timestamp plus the printing user's credit — byte-for-byte the screen's text.
      pw.SizedBox(height: 4),
      pw.Center(
        child: pw.Text(
          pdfArabic(pdfIssueLine()),
          style: const pw.TextStyle(
              fontSize: 7, color: ReportPdfColors.subtleText),
          textDirection: kPdfShapedTextDirection,
          textAlign: pw.TextAlign.center,
        ),
      ),
    ],
  );
}

/// سطر «توقيت الإصدار …  بواسطة …» الموحد — صيغته هي ما يرسمه
/// `ReportSignatureFooter` على الشاشة، فتبقى المطبوعة والشاشة وجهين لمستند واحد.
/// The canonical «توقيت الإصدار … بواسطة …» line — exactly the wording
/// `ReportSignatureFooter` paints on screen, so print and screen stay two faces of one document.
///
/// بلا جلسة (اسم فارغ) يُطبع التوقيت وحده: لا نسبة لطابع مجهول على مستند رسمي.
/// With no session (blank name) only the timestamp prints — an official document never credits
/// an unknown printer.
String pdfIssueLine([DateTime? at]) {
  final now = at ?? DateTime.now();
  final stamp =
      '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year} '
      '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  final printedBy = ReportPrintIdentity.printedBy;
  return printedBy == null
      ? 'توقيت الإصدار: $stamp'
      : 'توقيت الإصدار: $stamp    بواسطة: $printedBy';
}

pw.Widget _signatureSlot(String label) {
  return pw.Column(
    children: [
      pw.Container(width: 110, height: 0.5, color: PdfColors.grey600),
      pw.SizedBox(height: 3),
      pw.Text(
        pdfArabic(label),
        style: const pw.TextStyle(fontSize: 8),
        textDirection: kPdfShapedTextDirection,
      ),
    ],
  );
}
