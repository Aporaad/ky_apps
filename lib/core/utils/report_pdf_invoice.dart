import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'report_pdf_arabic.dart';
import 'report_pdf_page.dart';

/// وحدة قالب الفواتير الموحّدة — تتمة لوحدة الترويسة/التذييل (`report_pdf_page.dart`).
/// The unified invoice-document template — the companion to the header/footer module.
///
/// تستهلكها الفواتير الأربع (مبيعات / مردود مبيعات / مشتريات / مردود مشتريات) بدل تكرار
/// `_field/_tripletRow/_rule/_totalsBlock` في كل مولّد، فتتطابق القوالب حرفياً.
/// All four documents consume this single unit instead of each carrying its own private
/// field/rule/totals helpers, so the four templates stay byte-for-byte identical.
///
/// ── لا مربعات فاصلة، وتظليل خلف نص العنوان فقط لا الصف كامل. المجموعات تُفصل بتباعد
///    ضيّق وخط شعرّي أسفل الكتلة. الحقول تُحزم بميزانية `flex` فَيَسَع السطر أكبر عدد منها.
/// ── No separator boxes; the gold ground sits only behind a section title, never the whole
///    row. Groups are separated by tight spacing and one hairline under the block. Fields are
///    packed by a `flex` budget, so each line holds as many as fit.
///
/// ── الاتجاه: يُبنى المستند داخل `MultiPage(textDirection: rtl)`، فيرث كل `pw.Row/pw.Column`
///    الاتجاه من `Directionality` ويوضع الحقل الأول أقصى اليمين. المحاذاة داخل الخلايا عبر
///    `textAlign: right`؛ أما النص فيبقى ltr مشكَّلاً مسبقاً (`kPdfShapedTextDirection`).
/// ── Direction: the sheet renders inside `MultiPage(textDirection: rtl)`, so every Row/Column
///    inherits it through `Directionality` and the first field lands at the RIGHT edge. Cell
///    text is right-aligned via `textAlign`, while the glyphs stay pre-shaped ltr.
///
/// ── لا قصّ: قيم الحقول والنصوص الحرّة تلتف (wrap) بلا `overflow: clip` ولا `maxLines` ضيّق،
///    فلا تُقطع الحروف العربية عند حدود الخلية.
/// ── No clipping: field values and free text wrap instead of being cut with `overflow: clip`
///    or a tight `maxLines`, so Arabic letters are never sliced at a cell boundary.

// ─── مفاتيح القياس / layout tokens ──────────────────────────────────────────────

/// عدد وحدات `flex` في السطر الواحد — كلما قلّت الحقول الطويلة زاد عددها بالسطر.
/// Flex units per line — fewer wide fields means more fields share a line.
const int kInvoiceFlexPerLine = 4;

const double _gapBetweenFields = 8; // تباعد أفقي واضح بين الحقول / clear horizontal gap
const double _gapBetweenLines = 3; // تباعد رأسي بين أسطر الحقول / vertical line gap
const double _gapBetweenSections = 4; // مسافة بين المجموعات / space between groups

// ─── نماذج الحقول / field models ────────────────────────────────────────────────

/// حقل واحد: تسمية صغيرة فوق قيمة. `span` يمتده على السطر كاملاً (للبيان)،
/// و`flex` يوسّع عرضه النسبي داخل السطر، و`endLine` يقفل السطر عنده.
/// One field: a tiny caption above its value. `span` stretches it across the whole line
/// (free text such as the note), `flex` widens it relative to its neighbours, and
/// `endLine` closes the line right after it.
class InvoiceField {
  const InvoiceField(
    this.label,
    this.value, {
    this.emphasis = InvoiceFieldStyle.plain,
    this.span = false,
    this.flex = 1,
    this.endLine = false,
    this.startLine = false,
  }) : fitLine = false;

  /// حقل بارز عريض (اسم الطرف) — أكبر وبمساحتين ليُقرأ بلا التفاف.
  /// A prominent, wide field (the party name) — larger and two units wide so it reads
  /// without wrapping.
  const InvoiceField.key(this.label, this.value)
    : emphasis = InvoiceFieldStyle.primary,
      span = false,
      flex = 2,
      endLine = false,
      startLine = false,
      fitLine = false;

  /// حقل يقفل سطره — يبقي الأسطر متوازنة / a field that closes its own line.
  const InvoiceField.last(
    this.label,
    this.value, {
    this.flex = 1,
    this.startLine = false,
  }) : emphasis = InvoiceFieldStyle.plain,
       span = false,
       endLine = true,
       fitLine = false;

  /// سطر نصي حر يمتد على عرض الورقة (التنبيهات) — يلتف إن طال
  /// Free text spanning the full width (warnings); it wraps when long.
  const InvoiceField.note(this.label, this.value)
    : emphasis = InvoiceFieldStyle.plain,
      span = true,
      flex = 1,
      endLine = false,
      startLine = false,
      fitLine = false;

  /// حقل نصي على سطر واحد فقط: يأخذ عرض السطر كاملاً ويتناسب حجم خطه معه
  /// بلا قصّ — للبيان وللمبلغ كتابةً.
  /// A free-text field on exactly one line: it takes the whole width and its font shrinks
  /// to fit that line, never clipped — used for the description and the amount in words.
  const InvoiceField.fit(this.label, this.value, {this.flex = 1})
    : emphasis = InvoiceFieldStyle.plain,
      span = true,
      endLine = false,
      startLine = false,
      fitLine = true;

  final String label;
  final String value;
  final InvoiceFieldStyle emphasis;

  /// يمتد على السطر كاملاً / spans the whole line.
  final bool span;

  /// الوزن النسبي داخل السطر / relative width inside its line.
  final double flex;

  /// يقفل السطر الحالي بعده / closes the current line after this field.
  final bool endLine;

  /// يبدأ سطراً جديداً قبله — يعزل زوج «البيان / أدخلها» في آخر القسم.
  /// Starts a fresh line before this field — isolates the «البيان / أدخلها» pair at the
  /// end of its section.
  final bool startLine;

  /// سطر واحد بخط يتناسب مع العرض / one line whose font adapts to the width.
  final bool fitLine;

  /// فارغ عند غياب القيمة أو كونها «—» — القسم الذي لا حقول فيه لا يُطبع أصلاً.
  /// Empty when the value is missing or a dash — a section with no fields is dropped.
  bool get isEmpty => value.trim().isEmpty || value.trim() == '—';
}

/// درجة إبراز الحقل / how strongly a field is rendered.
enum InvoiceFieldStyle { plain, primary, accent }

/// مجموعة حقول بعنوان — القسم يصبح بطاقة عنوان وأسطراً تحته، بلا أي إطار.
/// A titled group of fields: a caption chip plus its lines, no frame.
class InvoiceSection {
  const InvoiceSection(this.title, this.fields);

  final String title;
  final List<InvoiceField> fields;

  /// الحقول غير الفارغة فقط — بلا أعمدة «—» اليتيمة على الورقة الرسمية.
  /// Only the populated fields — an official sheet never prints empty dash columns.
  List<InvoiceField> get visibleFields =>
      fields.where((f) => !f.isEmpty).toList(growable: false);
}

// ─── كتلة الحقول / the field block ──────────────────────────────────────────────

/// يبني كتلة بيانات الفاتورة: لكل قسم بطاقة عنوان ذهبية حول نصها فقط وأسطر حقول تحته.
/// Builds the invoice data block: each section is a gold title chip (shading the title text
/// only) followed by its field lines; no boxes, tight spacing, RTL, no clipping.
pw.Widget invoiceInfoBlock(
  List<InvoiceSection> sections, {
  int flexPerLine = kInvoiceFlexPerLine,
}) {
  final visible = sections
      .map((s) => (title: s.title, fields: s.visibleFields))
      .where((s) => s.fields.isNotEmpty)
      .toList(growable: false);

  if (visible.isEmpty) return pw.SizedBox();

  final children = <pw.Widget>[];

  for (var i = 0; i < visible.length; i++) {
    if (i > 0) children.add(pw.SizedBox(height: _gapBetweenSections));
    children.add(_sectionBand(visible[i].title));
    children.add(pw.SizedBox(height: 2));
    children.addAll(_sectionLines(visible[i].fields, flexPerLine));
  }

  // خط سفلي وحيد يغلق الكتلة قبل جدول الأصناف
  // One closing rule separating the block from the items table.
  children.add(pw.SizedBox(height: 3));
  children.add(_hairline());

  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: children,
  );
}

/// بطاقة عنوان القسم: خلفية ذهبية حول النص فقط (لا الصف كامل)، محاذاتة لليمين.
/// The section title chip: a gold ground behind the text only (never the whole row),
/// pushed to the right edge under RTL.
pw.Widget _sectionBand(String title) {
  return pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.start, // أقصى اليمين تحت rtl / right under rtl
    children: [
      pw.Container(
        color: ReportPdfColors.headerBgSoft,
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 1.4),
        child: pw.Text(
          pdfArabic(title),
          style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
          textDirection: kPdfShapedTextDirection,
        ),
      ),
    ],
  );
}

/// يحزم الحقول في أسطر بميزانية `flex`: الحقل الممتد يقفل السطر ويأخذ سطره وحده.
/// Packs fields into lines by a `flex` budget: a spanning item closes the line and takes its
/// own. `.last` and a full budget both flush, so lines stay balanced and hold as many fields
/// as their widths allow.
List<pw.Widget> _sectionLines(List<InvoiceField> fields, int budget) {
  final lines = <List<InvoiceField>>[];
  var pending = <InvoiceField>[];
  var used = 0.0;

  void flush() {
    if (pending.isEmpty) return;
    lines.add(pending);
    pending = <InvoiceField>[];
    used = 0;
  }

  for (final field in fields) {
    // بداية سطر مفروضة: لا تُلحق الحقل بسطر سابق مهما تبقّى من ميزانيته
    // A forced line start: never append the field to a previous line, whatever budget
    // remains.
    if (field.startLine && pending.isNotEmpty) flush();

    if (field.span) {
      flush();
      lines.add(<InvoiceField>[field]);
      continue;
    }
    // الحقل التالي لا يدخل السطر الحالي إن تجاوز الميزانية — يُبدأ سطر جديد
    // The next field starts a fresh line when it would overflow the budget.
    if (used > 0 && used + field.flex > budget) flush();
    pending.add(field);
    used += field.flex;
    if (field.endLine) flush();
  }
  flush();

  return [
    for (var i = 0; i < lines.length; i++) ...[
      if (i > 0) pw.SizedBox(height: _gapBetweenLines),
      _fieldLine(lines[i]),
    ],
  ];
}

/// سطر حقول واحد — الحقول تتباعد بمسافة ضيّقة ولا حدود بينها إطلاقاً.
/// One field line: tight fixed spacing, no borders at all. Under RTL the first field is
/// placed at the right edge.
pw.Widget _fieldLine(List<InvoiceField> line) {
  final children = <pw.Widget>[];

  for (var i = 0; i < line.length; i++) {
    if (i > 0) children.add(pw.SizedBox(width: _gapBetweenFields));
    children.add(
      pw.Expanded(
        flex: line[i].span ? 1 : line[i].flex.round(),
        child: invoiceField(line[i]),
      ),
    );
  }

  return pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: children);
}

/// حقل واحد: تسمية باهتة صغيرة فوق القيمة. بلا صندوق؛ المحاذاة لليمين والنص لا يُقصّ.
/// One field: a tiny muted caption above the value — no box, right-aligned, never clipped.
///
/// ── لا `FittedBox` على النص: حزمة `pdf` لا تُصغّر نصاً داخل صف بلا ارتفاع محدود،
///    فكانت القيمة تُرسم بحجمها الكامل وتتجاوز خليتها فتلتصق بالحقل المجاور وتُقطع.
///    الآن تلتف القيمة داخل عرض حقلها (بلا قصّ ولا maxLines) فيبقى كل حرف سليماً.
/// ── No `FittedBox` on text: inside a Row with unbounded height the pdf package never
///    scales the child, so a value was painted at full size, overflowed its cell, collided
///    with the neighbouring field and got sliced. Values now wrap inside their own field
///    (no clip, no tight maxLines), keeping every Arabic letter intact.
pw.Widget invoiceField(InvoiceField field) {
  final value = field.value.trim();
  final valueStyle = pw.TextStyle(
    fontSize: switch (field.emphasis) {
      InvoiceFieldStyle.primary => 9.8,
      InvoiceFieldStyle.accent => 9.2,
      InvoiceFieldStyle.plain => 8.6,
    },
    lineSpacing: 1.6,
    fontWeight: field.emphasis == InvoiceFieldStyle.plain
        ? pw.FontWeight.normal
        : pw.FontWeight.bold,
    color: field.emphasis == InvoiceFieldStyle.accent
        ? ReportPdfColors.accentBlue
        : PdfColors.black,
  );

  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start, // أقصى اليمين تحت rtl / right under rtl
    mainAxisSize: pw.MainAxisSize.min,
    children: [
      pw.Text(
        pdfArabic(field.label),
        style: const pw.TextStyle(
          fontSize: 7,
          lineSpacing: 1.4,
          color: ReportPdfColors.subtleText,
        ),
        textDirection: kPdfShapedTextDirection,
        textAlign: pw.TextAlign.right,
      ),
      pw.SizedBox(height: 1.5),
      pw.Text(
        pdfArabic(value.isEmpty ? '—' : value),
        softWrap: true,
        style: valueStyle,
        textDirection: kPdfShapedTextDirection,
        textAlign: pw.TextAlign.right,
      ),
    ],
  );
}

// ─── خلاصة الفاتورة / the totals strip ──────────────────────────────────────────

/// خلية في شريط الخلاصة: تسمية فوق رقم. `highlight` يلوّن الرقم بالأزرق
/// ويضع خط أساس تحته — تمييز بلا صندوق.
/// One cell of the totals strip. A highlighted figure is tinted and underlined by a
/// baseline rule — emphasis without a box.
class InvoiceTotalsItem {
  const InvoiceTotalsItem(this.label, this.value, {this.highlight = false});

  final String label;

  /// النص مُنسَّقاً مسبقاً (salesNumber / purchaseNumber) — الوحدة لا تعرف التنسيقات
  /// Pre-formatted text (salesNumber / purchaseNumber) — this unit knows no formatting.
  final String value;
  final bool highlight;
}

/// شريط الخلاصة: خانات بمسافات ثابتة في سطر واحد، يُفتح بخط شعرّي علوي ويُغلق بخط
/// سفلي — لا إطار خارجي ولا مربعات بين الأرقام.
/// The totals strip: evenly spaced figures in one line, opened and closed by hairlines —
/// no outer frame, no boxes between the numbers.
pw.Widget invoiceTotalsRow(List<InvoiceTotalsItem> items) {
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      _hairline(),
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 4),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) pw.SizedBox(width: _gapBetweenFields),
              pw.Expanded(child: _totalsCell(items[i])),
            ],
          ],
        ),
      ),
      _hairline(),
    ],
  );
}

pw.Widget _totalsCell(InvoiceTotalsItem item) {
  return pw.Column(
    mainAxisSize: pw.MainAxisSize.min,
    crossAxisAlignment: pw.CrossAxisAlignment.center,
    children: [
      pw.Text(
        pdfArabic(item.label),
        style: pw.TextStyle(
          fontSize: 7.4,
          lineSpacing: 1.4,
          fontWeight: item.highlight ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: item.highlight
              ? ReportPdfColors.accentBlue
              : ReportPdfColors.subtleText,
        ),
        textDirection: kPdfShapedTextDirection,
        textAlign: pw.TextAlign.center,
      ),
      pw.SizedBox(height: 1.5),
      pw.Text(
        pdfArabic(item.value.isEmpty ? '—' : item.value),
        softWrap: true,
        style: pw.TextStyle(
          fontSize: item.highlight ? 11 : 9.2,
          lineSpacing: 1.4,
          fontWeight: pw.FontWeight.bold,
          color: item.highlight ? ReportPdfColors.accentBlue : PdfColors.black,
        ),
        textDirection: kPdfShapedTextDirection,
        textAlign: pw.TextAlign.center,
      ),
      // خط الأساس يميز الرقم المهم وحده — بديل المربع القديم
      // The baseline rule marks the key figure alone — the old box's replacement.
      if (item.highlight) ...[
        pw.SizedBox(height: 1.5),
        pw.Container(width: 34, height: 0.6, color: ReportPdfColors.accentBlue),
      ],
    ],
  );
}

// ─── مساعدات مشتركة / shared micro-helpers ──────────────────────────────────────

/// خط شعرّي أفقي رفيع — الفاصل الوحيد المستخدم في القالب
/// A thin horizontal rule — the only separator the template uses.
pw.Widget _hairline() => pw.Divider(
      height: 0.5,
      thickness: 0.3,
      color: ReportPdfColors.border,
    );

/// يبني صف تعريف المستند أسفل الترويسة: نص يمين + نص يسار باهت (من طبعه).
/// The identity row under the header: a right note plus a muted left note (the printer).
pw.Widget invoiceMetaRow({required String rightText, String? leftText}) {
  return pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Expanded(
        child: pw.Text(
          pdfArabic(rightText),
          softWrap: true,
          style: const pw.TextStyle(fontSize: 9),
          textDirection: kPdfShapedTextDirection,
          textAlign: pw.TextAlign.right,
        ),
      ),
      if (leftText != null && leftText.isNotEmpty)
        pw.Text(
          pdfArabic(leftText),
          style: const pw.TextStyle(
            fontSize: 8.5,
            color: ReportPdfColors.subtleText,
          ),
          textDirection: kPdfShapedTextDirection,
          textAlign: pw.TextAlign.left,
        ),
    ],
  );
}
