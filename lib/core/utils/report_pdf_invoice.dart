import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'report_pdf_arabic.dart';
import 'report_pdf_page.dart';

/// وحدة قالب الفواتير الموحّدة — تتمة لوحدة الترويسة/التذييل (`report_pdf_page.dart`).
/// The unified invoice-document template — the companion to the header/footer module.
///
/// كانت كل مولّدات الفواتير الأربعة (مبيعات / مردود مبيعات / مشتريات / مردود مشتريات)
/// تكرّر نفس الدوال الخاصة بها: `_field` و`_tripletRow` و`_rule` و`_totalsBlock`، فتغيّر
/// تصميم فاتورة واحدة كان يعني تعديل أربعة ملفات — ولهذا بدأت القوالب تتباعد.
/// كل مولّد الآن يستهلك هذه الوحدة فقط، فتتطابق القوالب الأربعة حرفياً.
///
/// The four invoice builders each carried their own private `_field` / `_tripletRow` /
/// `_rule` / `_totalsBlock`, so restyling one document meant editing four files — which is
/// exactly how the templates drifted apart. Every builder now consumes this single unit and
/// the four documents are byte-for-byte the same layout.
///
/// ── لا مربعات فاصلة بين الحقول: المستند الرسمي يُقرأ من أسطره لا من صناديقه. المجموعة
///    تُعرَّف بشريط عنوان ذهبي خفيف وخط شعرّي رقيق تحتها فقط.
/// ── No separator boxes between fields: an official document is read from its lines, not
///    from its boxes. A group is defined by a light gold caption band and a hairline rule
///    under it — nothing else.

// ─── مفاتيح القياس / layout tokens ──────────────────────────────────────────────

/// عرض الحقل الافتراضي داخل قسم (3 حقول في السطر)
/// Default field weight inside a section (three fields per line).
const double kInvoiceFieldFlex = 1;

/// عدد الأعمدة في سطر الحقول — ثابت ثلاثة لتقليل ارتفاع الورقة
/// Columns per field line — fixed at three so the sheet stays short.
const int kInvoiceFieldColumns = 3;

// ─── نماذج الحقول / field models ────────────────────────────────────────────────

/// حقل واحد: تسمية صغيرة فوق قيمة. `span` يمتده على السطر كاملاً (للبيان)،
/// و`flex` يوسّع عرضه النسبي داخل السطر، و`endLine` يقفل السطر عنده.
/// One field: a small caption above its value. `span` stretches it across the whole line
/// (free text such as the note), `flex` widens it relative to its neighbours, and
/// `endLine` closes the line right after it — which is how a builder keeps its rows
/// balanced when a section holds four or five fields.
class InvoiceField {
  const InvoiceField(
    this.label,
    this.value, {
    this.emphasis = InvoiceFieldStyle.plain,
    this.span = false,
    this.flex = kInvoiceFieldFlex,
    this.endLine = false,
  });

  /// حقل بارز (رقم المستند، اسم الطرف) — أكبر وبلا لون حتى لا ينافس الخلاصة.
  /// A prominent field (document number, party name) — larger, untinted so it never
  /// competes with the totals.
  const InvoiceField.key(this.label, this.value)
    : emphasis = InvoiceFieldStyle.primary,
      span = false,
      flex = kInvoiceFieldFlex,
      endLine = false;

  /// حقل يقفل سطره (الرابع في مجموعة من أربعة) — يبقي الأسطر متوازنة
  /// A field that closes its own line (the fourth of a group) — keeps the lines even.
  const InvoiceField.last(this.label, this.value, {this.flex = kInvoiceFieldFlex})
    : emphasis = InvoiceFieldStyle.plain,
      span = false,
      endLine = true;

  /// سطر نصي حر يمتد على عرض الورقة (البيان، التنبيهات)
  /// Free text spanning the full width (the note, warnings).
  const InvoiceField.note(this.label, this.value)
    : emphasis = InvoiceFieldStyle.plain,
      span = true,
      flex = kInvoiceFieldFlex,
      endLine = false;

  final String label;
  final String value;
  final InvoiceFieldStyle emphasis;

  /// يمتد على السطر كاملاً / spans the whole line.
  final bool span;

  /// الوزن النسبي داخل السطر / relative width inside its line.
  final double flex;

  /// يقفل السطر الحالي بعده / closes the current line after this field.
  final bool endLine;

  /// فارغ عند غياب القيمة أو كونها «—» — القسم الذي لا حقول فيه لا يُطبع أصلاً.
  /// Empty when the value is missing or a dash — a section with no fields is dropped.
  bool get isEmpty => value.trim().isEmpty || value.trim() == '—';
}

/// درجة إبراز الحقل / how strongly a field is rendered.
enum InvoiceFieldStyle { plain, primary, accent }

/// مجموعة حقول بعنوان — القسم يصبح شريطاً عنوانياً وأسطراً تحته، بلا أي إطار.
/// A titled group of fields: a section renders as a caption band plus its lines, no frame.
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

/// يبني كتلة بيانات الفاتورة: لكل قسم شريط عنوان ذهبي نحيل وأسطر حقول تحته، والاقسام
/// تُفصل بخط شعرّي فقط. بلا مربعات أو فواصل بين الحقول.
/// Builds the invoice data block: every section is a slim gold caption band followed by
/// its field lines, sections separated by a hairline only — no boxes, no field rules.
pw.Widget invoiceInfoBlock(List<InvoiceSection> sections) {
  final visible = sections
      .map((s) => (title: s.title, fields: s.visibleFields))
      .where((s) => s.fields.isNotEmpty)
      .toList(growable: false);

  if (visible.isEmpty) return pw.SizedBox();

  final children = <pw.Widget>[];

  for (var i = 0; i < visible.length; i++) {
    if (i > 0) children.add(pw.SizedBox(height: 5));
    children.add(_sectionBand(visible[i].title));
    children.add(pw.SizedBox(height: 3));
    children.addAll(_sectionLines(visible[i].fields));
  }

  // خط سفلي وحيد يغلق الكتلة قبل جدول الأصناف
  // One closing rule separating the block from the items table.
  children.add(pw.SizedBox(height: 4));
  children.add(_hairline());

  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: children,
  );
}

/// شريط عنوان القسم: خلفية ذهبية خفيفة بنصها الأساسي — نفس لون ترويسة الجدول
/// The section band: a light gold ground with its primary caption — the table header colour.
pw.Widget _sectionBand(String title) {
  return pw.Container(
    color: ReportPdfColors.headerBg,
    padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 1.6),
    child: pw.Text(
      pdfArabic(title),
      style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold),
      textDirection: kPdfShapedTextDirection,
    ),
  );
}

/// يحوّل قائمة حقول إلى أسطر: الحقل الممتد يقفل السطر الحالي ويأخذ سطره وحده.
/// Lays fields into lines: a spanning item closes the current line and takes its own.
List<pw.Widget> _sectionLines(List<InvoiceField> fields) {
  final lines = <List<InvoiceField>>[];
  var pending = <InvoiceField>[];

  void flush() {
    if (pending.isEmpty) return;
    lines.add(pending);
    pending = <InvoiceField>[];
  }

  for (final field in fields) {
    if (field.span) {
      flush();
      lines.add(<InvoiceField>[field]);
      continue;
    }
    pending.add(field);
    // endLine يقفل السطر مبكراً — لا يتيمّن حقل رابع بمفرده
    // endLine closes the line early, so a fourth field never sits orphaned alone.
    if (field.endLine || pending.length >= kInvoiceFieldColumns) flush();
  }
  flush();

  return [
    for (var i = 0; i < lines.length; i++) ...[
      if (i > 0) pw.SizedBox(height: 2.5),
      _fieldLine(lines[i]),
    ],
  ];
}

/// سطر حقول واحد — الحقول تتباعد بمسافة ثابتة ولا حدود بينها إطلاقاً
/// One field line: fixed spacing between fields, no borders at all.
pw.Widget _fieldLine(List<InvoiceField> line) {
  final children = <pw.Widget>[];

  for (var i = 0; i < line.length; i++) {
    if (i > 0) children.add(pw.SizedBox(width: 10));
    children.add(
      pw.Expanded(flex: line[i].flex.round(), child: invoiceField(line[i])),
    );
  }

  // سطر ممتد واحد (البيان) لا يحتاج توسيعاً — Expanded يكفي
  // A single spanning line needs nothing extra; Expanded already fills it.
  return pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: children,
  );
}

/// حقل واحد: تسمية باهتة صغيرة فوق القيمة. بلا صندوق، بلا خط، بلا خلفية.
/// One field: a tiny muted caption above the value — no box, no rule, no ground.
pw.Widget invoiceField(InvoiceField field) {
  final value = field.value.trim();

  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    mainAxisSize: pw.MainAxisSize.min,
    children: [
      pw.Text(
        pdfArabic(field.label),
        style: const pw.TextStyle(fontSize: 6.2, color: ReportPdfColors.subtleText),
        textDirection: kPdfShapedTextDirection,
      ),
      pw.SizedBox(height: 0.8),
      pw.Text(
        pdfArabic(value.isEmpty ? '—' : value),
        maxLines: field.span ? 3 : 1,
        overflow: pw.TextOverflow.clip,
        style: pw.TextStyle(
          fontSize: switch (field.emphasis) {
            InvoiceFieldStyle.primary => 9,
            InvoiceFieldStyle.accent => 8.5,
            InvoiceFieldStyle.plain => 8,
          },
          fontWeight: field.emphasis == InvoiceFieldStyle.plain
              ? pw.FontWeight.normal
              : pw.FontWeight.bold,
          color: field.emphasis == InvoiceFieldStyle.accent
              ? ReportPdfColors.accentBlue
              : PdfColors.black,
        ),
        textDirection: kPdfShapedTextDirection,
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
/// The totals strip: evenly spaced figures in one line, opened by a hairline above and
/// closed by one below — no outer frame, no boxes between the numbers.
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
              if (i > 0) pw.SizedBox(width: 8),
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
          fontSize: 6.8,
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
        maxLines: 1,
        overflow: pw.TextOverflow.clip,
        style: pw.TextStyle(
          fontSize: item.highlight ? 10.5 : 8.5,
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

/// يبني صف تعريف المستند أسفل الترويسة: نص يمين + نص يسار باهت (من طبعه)
/// The identity row under the header: a right note plus a muted left note (the printer).
pw.Widget invoiceMetaRow({required String rightText, String? leftText}) {
  return pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      invoiceMetaText(rightText),
      if (leftText != null && leftText.isNotEmpty)
        pw.Text(
          pdfArabic(leftText),
          style: const pw.TextStyle(fontSize: 8.5, color: ReportPdfColors.subtleText),
          textDirection: kPdfShapedTextDirection,
        ),
    ],
  );
}

/// نص سطر واحد بحد أقصى حتى لا ينكسر صف الترويسة عند تطويل الفرع أو النوع
/// At most one line, so the header row never breaks when the branch or type strings grow.
pw.Widget invoiceMetaText(String text, {double fontSize = 9}) {
  return pw.Expanded(
    child: pw.Text(
      pdfArabic(text),
      maxLines: 1,
      overflow: pw.TextOverflow.clip,
      style: pw.TextStyle(fontSize: fontSize),
      textDirection: kPdfShapedTextDirection,
    ),
  );
}
