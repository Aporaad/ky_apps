import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/report_pdf_arabic.dart';
import '../../../../core/utils/report_pdf_fonts.dart';
import '../../data/models/cutting_bill_detail_model.dart';
import '../../data/models/cutting_model_item.dart';
import '../../data/models/cutting_piece_item.dart';
import '../../data/models/tailoring_parse.dart';

/// قوالب إخراج فاتورة التفصيل: التفصيلي على الشاشة، أو بطاقة النظام القديمة بالحروف
/// Cutting-bill output templates: the screen-shaped detailed one, or the legacy card verbatim.
enum CuttingBillPdfTemplate {
  detailed('النموذج التفصيلي الحالي'),
  officialReceipt('بطاقة الفاتورة فقط — بلا ترويسة');

  const CuttingBillPdfTemplate(this.label);

  /// التسمية المعروضة في قائمة الاختيار
  /// The label shown in the chooser menu.
  final String label;
}

// ─── اللوحة: أرقام `فاتورة.pdf` نفسها، لا تقدير بعدها ──────────────────────────
// كل رقم أدناه منقول من ملف الأصل: استُخرجت صناديقه (مسارات m/l مغلقة بـ S أو f) ومواضع
// نصوصه (يسار النص وخط أساسه وأبعاد خطوطه) بفضاء اللوحة الخام الذي كتبته Oracle Reports،
// ثم أُعيد رسمها بنفس المقياس. فالطباعة لا تقريب لها ولا أوزان مرنة: إعادة رسم للشبكة
// الأصلية بوحداتها.
// Every number below is transcribed from the legacy file itself: its boxes (closed m/l paths
// ended by S or f), and every text's left edge, baseline and font size, all in the raw canvas
// space Oracle Reports wrote. Nothing here is estimated or flexible — it is the original grid.
//
// مقياس الأصل: أول مشغّل في التدفق `0.75 0 0 -0.75 0 841.92 cm`، أي أن نقطة اللوحة = 0.75 pt
// والبطاقة تبدأ عند (11.2, 11.2) وتنتهي عند (773.92, 359.2).
const double _k = 0.75;
const double _ox = 11.2;
const double _oy = 11.2;
const double _x1 = 773.92;
const double _y1 = 359.2;

/// عرض وصفحة البطاقة = حجم البطاقة تماماً، بلا هامش ولا ترويسة
/// The page IS the card: its exact size, no margin, no letterhead.
final double _cardW = (_x1 - _ox) * _k; // 572.04 pt ≈ 201.9 mm
final double _cardH = (_y1 - _oy) * _k; // 261.00 pt ≈  92.1 mm

/// dart:pdf يضع خط أساس النص عند `top + 1.303 × حجم الخط` (قيس على ملف مُولّد بالمشروع)،
/// وهذا الثابت يُقلب المطلوب إلى top فعلي حتى يستقر النص حيث يستقر في الأصل بالضبط.
/// dart:pdf draws the baseline at top + 1.303 × fontSize (measured with this project's fonts);
/// inverting it is what puts a caption exactly on the original's baseline.
const double _baselineDrop = 1.303;

double X(double raw) => (raw - _ox) * _k;
double Y(double raw) => (raw - _oy) * _k;
double SZ(double raw) => raw * _k;

// ─── لوحة الألوان: منقولة من البطاقة الأصلية ───────────────────────────────────
const PdfColor _red = PdfColor.fromInt(0xFFFF1A1A);
const PdfColor _rail = PdfColor.fromInt(0xFFE10600);
const PdfColor _yellow = PdfColor.fromInt(0xFFF7DF8E);
const PdfColor _blue = PdfColor.fromInt(0xFF1D4ED8);
const PdfColor _pink = PdfColor.fromInt(0xFFF6C8F3);
const PdfColor _ink = PdfColor.fromInt(0xFF000000);

/// يبني بطاقة فاتورة التفصيل الرسمية: صفحة لكل موديل، بحجم البطاقة نفسها.
/// Builds the official tailoring card: one page per model, the page sized to the card only.
///
/// لا ترويسة ولا تذييل ولا توقيعات — البطاقة وحدها كما تخرج من النظام القديم. والصناديق
/// الفارغة تُطبع إطارات فارغة كما في النموذج الورقي: إطار بلا بيانات، لا شرطة ولا مخترَع.
/// No letterhead, no footer, no signatures — the card alone, as the legacy system prints it.
/// Empty boxes stay empty outlines like the paper form: never a dash, never an invented value.
Future<Uint8List> buildCuttingBillOfficialReceiptPdf({
  required CuttingBillDetail detail,
  String? printedBy,
}) async {
  final theme = await ReportPdfFonts.theme();
  final doc = pw.Document(theme: theme);
  final format = PdfPageFormat(_cardW, _cardH);

  final models = detail.models;
  // فاتورة بلا موديلات تُطبع بطاقة واحدة بالمعلومات العامة، لا صفحة فارغة
  // A bill without models still prints one card with its common data, never a blank page.
  final cards = models.isEmpty ? <CuttingModelItem?>[null] : models;

  for (var i = 0; i < cards.length; i++) {
    doc.addPage(pw.Page(
      pageFormat: format,
      margin: const pw.EdgeInsets.all(0),
      build: (context) => _card(cards[i],
          index: i + 1, total: cards.length, detail: detail, printedBy: printedBy),
    ));
  }

  return doc.save();
}

// ─── البطاقة: Stack بإحداثيات الأصل ────────────────────────────────────────────
pw.Widget _card(
  CuttingModelItem? model, {
  required int index,
  required int total,
  required CuttingBillDetail detail,
  String? printedBy,
}) {
  final header = detail.header;
  final payment = detail.payment;
  final pieces = model?.pieces ?? const <CuttingPieceItem>[];
  final piece = pieces.isEmpty ? null : pieces.first;
  final specs = model?.specs ?? const CuttingModelSpecs();
  final orderNo = piece?.ohdId?.toString();
  final labels = detail.measureLabels;

  String? m(String key) => tailoringNumberOrNull(model?.measurements[key]);

  /// تسمية المقاس من قاموس الخادم، وعنوان الأصل خلفاً إن غاب أو بترجمة ناقصة
  /// The measure's caption comes from the server dictionary, the card's own caption is the
  /// fallback whenever the dictionary is silent or blank.
  String measure(String key, String caption) {
    final label = labels[key]?.trim();
    return (label == null || label.isEmpty) ? caption : label;
  }

  return pw.SizedBox(
    width: _cardW,
    height: _cardH,
    child: pw.Stack(children: [
      // ── الحواف والشريطان الأحمران: اليسار أعرض لأنه يحتضن عمود المال فوقه ──
      _rect(11.2, 11.2, _x1, _y1),
      _rect(11.2, 11.2, 53.9, _y1, fill: _rail),
      _rect(761.9, 11.2, 773.9, _y1, fill: _rail),
      _cap(20.5, 22.24, '$index', size: 10.72, color: PdfColors.white, bold: true),
      _cap(766.0, 22.24, '$index', size: 10.72, color: PdfColors.white, bold: true),

      // ── عمود المال: أربعة صناديق بيضاء فوق الشريط، وتسمياتها إلى يمينها ──
      _cell(35.8, 11.2, 125.9, 33.8, _moneyText(payment?.total), fill: PdfColors.white),
      _cap(139.84, 27.68, 'الإجمالي'),
      _cell(35.8, 35.2, 125.9, 57.8, _moneyText(piece?.price), fill: PdfColors.white),
      _cap(144.80, 51.68, 'السعر'),
      _cell(35.8, 59.2, 125.9, 81.8, _moneyText(payment?.paid), fill: PdfColors.white),
      _cap(141.44, 76.16, 'المدفوع'),
      _cell(35.8, 81.8, 125.9, 105.8, _moneyText(payment?.remaining?.abs()), fill: PdfColors.white),
      _cap(143.36, 100.16, 'المتبقي'),

      // ── التاريخ ──
      _cell(197.9, 18.7, 305.9, 47.2, _clean(header.date) ?? '', size: 18.72),
      _cap(314.88, 34.24, 'التاريخ'),

      // ── رقم الطلب وباركوده (بلا صندوق: نص حر كما في الأصل) ──
      _cap(538.88, 22.24, 'رقم الطلب'),
      _cap(518.08, 39.68, orderNo ?? '', size: 16, bold: true),
      if (orderNo != null) _barcode(360.0, 22.0, 512.0, 45.0, orderNo),

      // ── رقم الفاتورة ──
      _cell(605.9, 23.2, 701.9, 47.2, _invoiceNo(header)),
      _cap(716.96, 38.56, 'رقم الفاتوره'),

      // ── المستفيد والعميل: صناديق عريضة تُحاذي قيمها يمينها (بداية السطر العربي) ──
      _cell(488.0, 60.6, 701.9, 83.2,
          _clean(model?.beneficiary) ?? _clean(header.custName) ?? '', align: pw.Alignment.centerRight),
      _cap(717.60, 74.56, 'المستفيد'),
      _cell(488.0, 84.6, 701.9, 107.2, _clean(header.custName) ?? '', align: pw.Alignment.centerRight),
      _cap(726.24, 98.56, 'العميل'),

      // ── العدّادان ──
      _cell(281.9, 58.2, 341.9, 83.2, model == null ? '' : '${model.qty}', size: 14.72),
      _cap(353.92, 71.84, 'العدد للمستفيد'),
      _cell(281.9, 83.2, 341.9, 107.2, model == null ? '' : '${model.piecesCount}', size: 14.72),
      _cap(350.88, 94.24, 'العدد الكلي'),

      // ── اسم القصاص وتسميته فوق صندوقه، والمرجع وفئة الخياط ──
      _cell(185.9, 83.2, 269.9, 107.2, _clean(piece?.cutterName) ?? '',
          align: pw.Alignment.centerRight),
      _cap(198.24, 72.16, 'اسم القصاص', size: 13.28),
      _cell(35.8, 111.7, 125.9, 131.2, _clean(header.refNo) ?? ''),
      _cap(152.16, 130.24, 'المرجع'),
      _cell(185.9, 143.2, 269.9, 167.2, _clean(specs.tipperType) ?? '', size: 10.72),
      _cap(205.12, 132.16, 'فئة الخياط', size: 13.28),

      // ── عمود المقاسات الأيمن: صندوق عند الحافة وتسميته خارجها إلى اليمين ──
      _cell(653.9, 111.7, 701.9, 131.2, m('L1') ?? ''),
      _cap(721.76, 122.72, measure('L1', 'الطول')),
      _cell(653.9, 131.2, 701.9, 155.2, m('L2') ?? ''),
      _cap(721.92, 152.64, measure('L2', 'الكتف')),
      _cell(653.9, 159.7, 701.9, 179.2, m('L3') ?? ''),
      _cap(720.00, 170.72, measure('L3', 'طول اليد')),
      _cell(653.9, 183.7, 701.9, 203.2, m('L4') ?? ''),
      _cap(717.76, 202.24, measure('L4', 'الرقبة')),
      _cell(653.9, 209.3, 701.9, 227.2, m('L5') ?? ''),
      _cap(719.04, 218.72, measure('L5', 'العرض')),

      // ── عمود المواصفات الأوسط: خمس خانات لخصائص القطعة، بالترتيب الذي تصل به ──
      // الخانات بلا تسميات في الأصل، فتُملأ من مواصفات الموديل نفسها لا من تقدير حر.
      _cell(533.9, 110.9, 653.9, 131.2, _clean(specs.neckType) ?? ''),
      _cell(533.9, 137.3, 653.9, 155.2, _clean(specs.hegaziType) ?? ''),
      _cell(533.9, 161.3, 653.9, 179.2, _clean(specs.comCabakType) ?? ''),
      _cell(533.9, 185.3, 653.9, 203.2, _clean(specs.gabzorType) ?? ''),
      _cell(533.9, 209.3, 653.9, 227.2, _clean(specs.pocketOrWithout) ?? ''),

      // ── جيب الصدر، تطريز، جبزور يد ──
      _cap(435.84, 106.24, 'جيب الصدر'),
      _cell(413.9, 110.9, 533.9, 131.2, _clean(specs.mobilePocket) ?? ''),
      _cell(413.9, 135.7, 473.9, 155.2, piece?.embroideryNo?.toString() ?? '', size: 10.72),
      _cap(488.00, 150.24, 'تطريز', size: 13.28, color: PdfColors.white),
      _rect(473.9, 137.3, 527.8, 155.2, fill: _red),
      _cap(472.00, 180.16, 'جبزور يد', size: 13.28, color: PdfColors.white),
      _rect(461.9, 167.2, 521.9, 191.2, fill: _red),

      // ── طقطق في الخلية الوردية ──
      _cap(281.92, 148.16, 'طقطق'),
      _cell(287.8, 156.6, 341.9, 179.2, _clean(specs.buttonNo) ?? '', size: 10.72, fill: _pink),

      // ── القماش ──
      _cap(124.96, 168.16, 'القماش', size: 13.28),
      _cell(29.9, 179.2, 257.9, 203.2, _clean(piece?.clothName) ?? '',
          align: pw.Alignment.centerRight),

      // ── موعد التسليم: خلية حمراء كما في الأصل ──
      _cell(281.9, 191.2, 329.9, 207.2, _clean(header.handingDate) ?? '',
          size: 13.28, fill: _red, fg: PdfColors.white),

      // ── هنش / ياردة / خبنة دبل ──
      _cell(275.8, 211.7, 329.9, 231.2, _num(piece?.hinsh), size: 10.72),
      _cap(336.64, 232.16, 'هنش'),
      _cell(275.8, 235.7, 329.9, 255.2, _num(piece?.yards), size: 10.72),
      _cap(336.64, 256.16, 'ياردة'),
      _cell(365.9, 239.2, 431.8, 263.2, 'خبنة دبل', size: 13.28,
          fill: (piece?.hasDoubleHabna ?? false) ? _blue : null,
          fg: (piece?.hasDoubleHabna ?? false) ? PdfColors.white : _ink),

      // ── طول الكبك ──
      _cell(389.9, 203.2, 467.8, 227.2, m('L10') ?? ''),
      _cap(474.08, 214.24, 'طول الكبك'),

      // ── صف المقاسات السفلي الأفقي: تسمية فوق صندوقها ──
      _cell(443.8, 239.2, 515.8, 263.2, m('L9') ?? ''),
      _cap(470.08, 236.64, measure('L9', 'طول الجبزور')),
      _cell(515.8, 239.2, 587.8, 263.2, m('L8') ?? ''),
      _cap(555.20, 238.24, measure('L8', 'الخطوة')),
      _cell(587.8, 239.2, 683.8, 263.2, m('L7') ?? ''),
      _cap(633.28, 236.64, measure('L7', 'وسط اليد')),
      _cell(683.8, 239.2, 755.8, 263.2, m('L6') ?? ''),
      _cap(720.96, 236.64, measure('L6', 'تنزيلة اليد')),

      // ── شريط أسفل البطاقة: الباركود وتاريخ/رقم الطلب ثم البيان الأصفر ──
      _rect(23.8, 224.0, 245.9, 260.0, fill: PdfColors.white),
      if (orderNo != null) _barcode(51.36, 226.0, 160.0, 258.0, '$orderNo$index'),
      _cap(164.16, 252.16, 'موعد التسلــــيم', size: 13.28),
      _cap(93.60, 288.48, '$orderNo$index', size: 16, bold: true),
      _cell(296.6, 272.3, 759.7, 292.3, _clean(header.details) ?? '',
          fill: _yellow, align: pw.Alignment.centerRight),

      // ── صندوقا الاستعجال ──
      _cell(269.9, 292.3, 497.9, 349.3, _clean(header.urgentNote) ?? '',
          size: 24, fill: _red, fg: PdfColors.white),
      _cell(497.9, 299.2, 761.9, 359.2, 'مستعجل', size: 40, fill: _red, fg: PdfColors.white),
      if (total > 1)
        _cap(626.88, 310.24, '$index', size: 10.72, color: PdfColors.white),

      // ── ختم الطباعة ──
      _cap(120.16, 318.56, _printStamp(header, printedBy), size: 12),
    ]),
  );
}

// ─── عناصر البطاقة ─────────────────────────────────────────────────────────────
// `Positioned` في dart:pdf لا يعرف width/height، فالقياس يُفرض على الابن بـ`SizedBox`.
// dart:pdf's Positioned takes no size, so every box below forces it on its child.

/// مستطيل (تعبئة أو إطار) بإحداثيات الأصل: يسار/أعلى/يمين/أسفل
pw.Widget _rect(double x0, double y0, double x1, double y1, {PdfColor? fill}) {
  return pw.Positioned(
    left: X(x0),
    top: Y(y0),
    child: pw.SizedBox(
      width: X(x1) - X(x0),
      height: Y(y1) - Y(y0),
      child: pw.Container(
        decoration: pw.BoxDecoration(
          color: fill,
          border: fill == null ? pw.Border.all(color: _ink, width: 0.5) : null,
        ),
      ),
    ),
  );
}

/// صندوق قيمة: حدّ أسود رفيع، محتوى بمحاذاة محددة، وفراغ إن لا بيانات
/// A value cell: thin black border, one aligned content, blank when there is no data.
pw.Widget _cell(
  double x0,
  double y0,
  double x1,
  double y1,
  String? text, {
  double size = 16,
  PdfColor? fill,
  PdfColor? fg,
  pw.Alignment align = pw.Alignment.center,
}) {
  return pw.Positioned(
    left: X(x0),
    top: Y(y0),
    child: pw.SizedBox(
      width: X(x1) - X(x0),
      height: Y(y1) - Y(y0),
      child: pw.Container(
        alignment: align,
        padding: const pw.EdgeInsets.symmetric(horizontal: 2),
        decoration: pw.BoxDecoration(
          color: fill,
          border: pw.Border.all(color: _ink, width: 0.5),
        ),
        child: pw.Text(
          pdfArabic(text ?? ''),
          style: pw.TextStyle(
            fontSize: SZ(size),
            fontWeight: pw.FontWeight.bold,
            color: fg ?? _ink,
          ),
          textDirection: kPdfShapedTextDirection,
        ),
      ),
    ),
  );
}

/// تسمية في موضعها الحرفي: يسارها وخط أساسها من الأصل، وحجم خطها من الأصل
/// A caption at its exact place: left edge, baseline and size all from the source.
pw.Widget _cap(
  double x,
  double baseline,
  String text, {
  double size = 10.72,
  PdfColor? color,
  bool bold = false,
}) {
  return pw.Positioned(
    left: X(x),
    top: Y(baseline) - _baselineDrop * SZ(size),
    child: pw.Text(
      pdfArabic(text),
      style: pw.TextStyle(
        fontSize: SZ(size),
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        color: color ?? _ink,
      ),
      textDirection: kPdfShapedTextDirection,
    ),
  );
}

/// باركود CODE128 داخل مستطيل محدد — رمز البطاقة الأصلية
pw.Widget _barcode(double x0, double y0, double x1, double y1, String data) {
  final w = X(x1) - X(x0);
  final h = Y(y1) - Y(y0);
  return pw.Positioned(
    left: X(x0),
    top: Y(y0),
    child: pw.SizedBox(
      width: w,
      height: h,
      child: pw.BarcodeWidget(
        barcode: pw.Barcode.code128(),
        data: data,
        width: w,
        height: h,
        drawText: false,
      ),
    ),
  );
}

// ─── قراءات القيم ──────────────────────────────────────────────────────────────
String? _invoiceNo(CuttingBillHeader header) {
  final manual = _clean(header.manualLabel);
  return manual ?? header.referenceLabel;
}

/// رقم مالي أو فراغ — بلا صلاحية المال لا يُطبع رقم أصلاً
/// A money figure or blank: without the money grant no figure prints at all.
String _moneyText(double? value) => value == null ? '' : tailoringNumber(value);

/// الصفر في هنش/ياردة لا يُطبع: الأصل يترك الخانة فارغة عند غيابه
/// Zero hides in hinsh/yards, as the original leaves those cells blank.
String _num(double? value) => (value == null || value == 0) ? '' : tailoringNumber(value);

String? tailoringNumberOrNull(double? value) => value == null ? null : tailoringNumber(value);

String _printStamp(CuttingBillHeader header, String? printedBy) {
  final at = _clean(header.printedAt);
  if (at == null) return '';
  final by = _clean(printedBy) ?? _clean(header.printedBy);
  return by == null ? at : '$at  $by';
}

/// تبيض القيمة: الفراغ والشرطة يصيران نصاً فارغاً — لا اختلاق في البطاقة
/// Blanks and dashes collapse to nothing: the card never invents a value.
String? _clean(String? value) {
  final text = (value ?? '').trim();
  if (text.isEmpty || text == '—') return null;
  return text;
}
