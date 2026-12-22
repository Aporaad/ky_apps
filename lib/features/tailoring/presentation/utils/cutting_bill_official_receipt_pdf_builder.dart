import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/arabic_encoding_utils.dart';
import '../../../../core/utils/report_pdf_arabic.dart';
import '../../../../core/utils/report_pdf_fonts.dart';
import '../../data/models/cutting_bill_detail_model.dart';
import '../../data/models/cutting_model_item.dart';
import '../../data/models/cutting_piece_item.dart';
import '../../data/models/tailoring_parse.dart';

/// قوالب إخراج فاتورة التفصيل: التفصيلي، البطاقة الرسمية، أو القيد المحاسبي المرتبط.
/// Cutting-bill output templates: detailed, official card, or the linked accounting entry.
enum CuttingBillPdfTemplate {
  detailed('النموذج التفصيلي الحالي'),
  officialReceipt('بطاقة الفاتورة فقط — بلا ترويسة'),
  invoiceEntry('قيد الفاتورة'),
  thermal80('طباعة الكاشير — 80 مم'),
  thermal58('طباعة الكاشير — 58 مم');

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

/// مسافة خط الأساس تحت أعلى صندوق النص في dart:pdf = 1.3027 × حجم الخط. الرقم مقيس لا
/// مقدَّر: قورن نصّنا بنص الأصل في فضاء إحداثيات واحد، فبقيت المسافة متطابقة عند كل الأحجام
/// (8.04 و 9.96 و 12) بعد أن صُححت قراءة `Td` في أداة القياس نفسها.
/// The baseline sits 1.3027 × fontSize below the text box top in dart:pdf. Measured, not
/// guessed: the residual was identical at every size (8.04, 9.96, 12) once the verifier's own
/// `Td` reading was fixed.
const double _baselineDrop = 1.3027;

double X(double raw) => (raw - _ox) * _k;
double Y(double raw) => (raw - _oy) * _k;
double sz(double raw) => raw * _k;

// ─── لوحة الألوان: منقولة من البطاقة الأصلية ───────────────────────────────────
// الأحمر ليس زينة في البطاقة: هو علامة الإلحاح. فاتورة عادية تُرسم بالأزرق والاصفر
// ولا يظهر شريط «مستعجل» أسفلها إطلاقاً — والإلحاح من `URGENT` لا من نوع الفاتورة.
// Red is not decoration here, it is the urgency mark: an ordinary bill is drawn in blue and
// yellow and its bottom «مستعجل» strip is not printed at all. Urgency comes from `URGENT`,
// never from the bill kind.
const PdfColor _red = PdfColor.fromInt(0xFFFF1A1A);
const PdfColor _rail = PdfColor.fromInt(0xFFE10600);
const PdfColor _yellow = PdfColor.fromInt(0xFFF7DF8E);
const PdfColor _blue = PdfColor.fromInt(0xFFA27E4E);
const PdfColor _pink = PdfColor.fromInt(0xFFF6C8F3);
const PdfColor _ink = PdfColor.fromInt(0xFF000000);

/// يبني بطاقة فاتورة التفصيل الرسمية: صفحة لكل طلب قماش في `MULTI_CLOTHS`، لا لكل موديل.
/// Builds the official tailoring card: one page per `MULTI_CLOTHS` fabric order, not per model.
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

  final cards = _officialReceiptCards(detail);

  for (var i = 0; i < cards.length; i++) {
    doc.addPage(
      pw.Page(
        pageFormat: format,
        margin: const pw.EdgeInsets.all(0),
        build:
            (context) => _card(
              context,
              cards[i].model,
              piece: cards[i].piece,
              index: i + 1,
              total: cards.length,
              detail: detail,
              printedBy: printedBy,
            ),
      ),
    );
  }

  return doc.save();
}

/// بطاقة لكل صف قماش فعلي؛ وفي الفاتورة الخالية من الأقمشة تبقى بطاقة عامة واحدة.
/// One card per real fabric row; a bill with no fabrics still gets one common card.
List<({CuttingModelItem? model, CuttingPieceItem? piece})>
_officialReceiptCards(CuttingBillDetail detail) {
  final cards = <({CuttingModelItem? model, CuttingPieceItem? piece})>[];

  for (final model in detail.models) {
    for (final piece in model.pieces) {
      cards.add((model: model, piece: piece));
    }
  }

  if (cards.isEmpty) cards.add((model: null, piece: null));
  return cards;
}

// ─── البطاقة: Stack بإحداثيات الأصل ────────────────────────────────────────────
/// البطاقة تُرسم داخل سياق الصفحة: القياس الحقيقي لعرض النص يحتاج الخط المسجَّل في المستند،
/// وبه وحده يصغر خط الاسم الطويل ليبقى كاملاً في خانته بدل أن يُقصّ.
/// The card is drawn inside the page context: real text-width measurement needs the font
/// registered in the document, which is what lets a long name shrink to stay whole.
pw.Widget _card(
  pw.Context context,
  CuttingModelItem? model, {
  required CuttingPieceItem? piece,
  required int index,
  required int total,
  required CuttingBillDetail detail,
  String? printedBy,
}) {
  final header = detail.header;
  final payment = detail.payment;
  // الإلحاح يقرّر اللوحة كلها: أحمر للمستعجل، وأزرق/أصفر للعادية
  // Urgency decides the whole palette: red for a rush bill, blue/yellow for an ordinary one.
  final urgent = header.urgent;
  final rail = urgent ? _rail : _blue;
  final accent = urgent ? _red : _blue;
  final specs = model?.specs ?? const CuttingModelSpecs();
  // الرقمان من مصدرهما المباشر: SALES_BILL.OHID للطلب، وMULTI_CLOTHS.OHDID للطلب الفرعي.
  // Both ids come from their direct source: SALES_BILL.OHID and MULTI_CLOTHS.OHDID.
  final orderNo = _idText(header.ohid);
  final subOrderNo = _idText(piece?.ohdId);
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
    child: pw.Stack(
      children: [
        // ── الحواف والشريطان الأحمران: اليسار أعرض لأنه يحتضن عمود المال فوقه ──
        _rect(11.2, 11.2, _x1, _y1),
        _rect(11.2, 11.2, 53.9, _y1, fill: rail),
        _rect(761.9, 11.2, 773.9, _y1, fill: rail),
        _cap(
          20.5,
          22.24,
          '$index',
          size: 10.72,
          color: PdfColors.white,
          bold: true,
        ),
        _cap(
          766.0,
          22.24,
          '$index',
          size: 10.72,
          color: PdfColors.white,
          bold: true,
        ),

        // ── عمود المال: أربعة صناديق بيضاء فوق الشريط، وتسمياتها إلى يمينها ──
        _cell(
          context,
          35.8,
          11.2,
          125.9,
          33.8,
          _moneyText(payment?.total),
          fill: PdfColors.white,
        ),
        _cap(139.84, 27.68, 'الإجمالي'),
        _cell(
          context,
          35.8,
          35.2,
          125.9,
          57.8,
          _moneyText(piece?.price),
          fill: PdfColors.white,
        ),
        _cap(144.80, 51.68, 'السعر'),
        _cell(
          context,
          35.8,
          59.2,
          125.9,
          81.8,
          _moneyText(payment?.paid),
          fill: PdfColors.white,
        ),
        _cap(141.44, 76.16, 'المدفوع'),
        _cell(
          context,
          35.8,
          81.8,
          125.9,
          105.8,
          _moneyText(payment?.remaining?.abs()),
          fill: PdfColors.white,
        ),
        _cap(143.36, 100.16, 'المتبقي'),

        // ── التاريخ ──
        _cell(
          context,
          197.9,
          18.7,
          305.9,
          47.2,
          _clean(header.date) ?? '',
          size: 18.72,
        ),
        _cap(314.88, 34.24, 'التاريخ'),

        // ── رقم الطلب وباركوده (بلا صندوق: نص حر كما في الأصل) ──
        _cap(538.88, 22.24, 'رقم الطلب'),
        _cap(518.08, 39.68, orderNo ?? '', size: 16, bold: true),
        if (orderNo != null) _barcode(360.0, 22.0, 512.0, 45.0, orderNo),

        // ── رقم الفاتورة ──
        _cell(context, 605.9, 23.2, 701.9, 47.2, _invoiceNo(header)),
        _cap(716.96, 38.56, 'رقم الفاتوره'),

        // ── المستفيد والعميل: صناديق عريضة تُحاذي قيمها يمينها (بداية السطر العربي) ──
        _cell(
          context,
          488.0,
          60.6,
          701.9,
          83.2,
          _clean(model?.beneficiary) ?? _clean(header.custName) ?? '',
          align: pw.TextAlign.right,
        ),
        _cap(717.60, 74.56, 'المستفيد'),
        _cell(
          context,
          488.0,
          84.6,
          701.9,
          107.2,
          _clean(header.custName) ?? '',
          align: pw.TextAlign.right,
        ),
        _cap(726.24, 98.56, 'العميل'),

        // ── العدّادان ──
        _cell(
          context,
          281.9,
          58.2,
          341.9,
          83.2,
          piece?.qty?.toString() ?? '',
          size: 14.72,
        ),
        _cap(353.92, 71.84, 'العدد للمستفيد'),
        _cell(
          context,
          281.9,
          83.2,
          341.9,
          107.2,
          model == null ? '' : '${header.piecesCount}',
          size: 14.72,
        ),
        _cap(350.88, 94.24, 'العدد الكلي'),

        // ── اسم القصاص وتسميته فوق صندوقه، والمرجع وفئة الخياط ──
        _cell(
          context,
          185.9,
          83.2,
          269.9,
          107.2,
          _clean(piece?.cutterName) ?? '',
          align: pw.TextAlign.right,
        ),
        _cap(198.24, 72.16, 'اسم القصاص', size: 13.28),
        _cell(context, 35.8, 111.7, 125.9, 131.2, _clean(header.refNo) ?? ''),
        _cap(152.16, 130.24, 'المرجع'),
        _cell(
          context,
          185.9,
          143.2,
          269.9,
          167.2,
          _clean(specs.tipperType) ?? '',
          size: 10.72,
        ),
        _cap(205.12, 132.16, 'فئة الخياط', size: 13.28),

        // ── عمود المقاسات الأيمن: صندوق عند الحافة وتسميته خارجها إلى اليمين ──
        _cell(context, 653.9, 111.7, 701.9, 131.2, m('L1') ?? ''),
        _cap(721.76, 122.72, measure('L1', 'الطول')),
        _cell(context, 653.9, 131.2, 701.9, 155.2, m('L2') ?? ''),
        _cap(721.92, 152.64, measure('L2', 'الكتف')),
        _cell(context, 653.9, 159.7, 701.9, 179.2, m('L3') ?? ''),
        _cap(720.00, 170.72, measure('L3', 'طول اليد')),
        _cell(context, 653.9, 183.7, 701.9, 203.2, m('L4') ?? ''),
        _cap(717.76, 202.24, measure('L4', 'الرقبة')),
        _cell(context, 653.9, 209.3, 701.9, 227.2, m('L5') ?? ''),
        _cap(719.04, 218.72, measure('L5', 'العرض')),

        // ── عمود المواصفات الأوسط: خمس خانات لخصائص القطعة، بالترتيب الذي تصل به ──
        // الخانات بلا تسميات في الأصل، فتُملأ من مواصفات الموديل نفسها لا من تقدير حر.
        _cell(
          context,
          533.9,
          110.9,
          653.9,
          131.2,
          _clean(model?.typeName) ?? '',
        ),
        _cell(
          context,
          533.9,
          185.3,
          653.9,
          203.2,
          _clean(specs.gabzorType) ?? '',
        ),
        _cell(
          context,
          533.9,
          161.3,
          653.9,
          179.2,
          _clean(specs.comCabakType) ?? '',
        ),
        _cell(
          context,
          533.9,
          137.3,
          653.9,
          155.2,
          _clean(specs.neckType) ?? '',
        ),
        _cell(
          context,
          533.9,
          209.3,
          653.9,
          227.2,
          _clean(specs.pocketOrWithout) ?? '',
        ),

        // ── جيب الصدر، تطريز، جبزور يد ──
        // الأحمر يُرسم قبل تسميته البيضاء: العكس يطمر التسمية تحته (ترتيب طبقات الأصل)
        // The red fill goes down before its white caption; the reverse would bury the caption.
        _cap(435.84, 106.24, 'جيب الصدر'),
        _cell(
          context,
          413.9,
          110.9,
          533.9,
          131.2,
          _clean(specs.mobilePocket) ?? '',
        ),
        _cell(
          context,
          413.9,
          135.7,
          473.9,
          155.2,
          piece?.embroideryNo?.toString() ?? '',
          size: 10.72,
        ),
        _rect(473.9, 137.3, 527.8, 155.2, fill: accent),
        _cap(488.00, 150.24, 'تطريز', size: 13.28, color: PdfColors.white),
        _rect(461.9, 167.2, 521.9, 191.2, fill: accent),
        _cap(472.00, 180.16, 'جبزور يد', size: 13.28, color: PdfColors.white),

        // ── طقطق في الخلية الوردية ──
        _cap(281.92, 148.16, 'طقطق'),
        _cell(
          context,
          287.8,
          156.6,
          341.9,
          179.2,
          _clean(specs.buttonNo) ?? '',
          size: 10.72,
          fill: _pink,
        ),

        // ── القماش ──
        _cap(124.96, 168.16, 'القماش', size: 13.28),
        _cell(
          context,
          29.9,
          179.2,
          257.9,
          203.2,
          _clean(piece?.clothName) ?? '',
          align: pw.TextAlign.right,
        ),

        // موعد التسليم حُذف بطلب صريح: لا الخلية الحمراء ولا تسميتها في البطاقة
        // The delivery-date column was removed on request: neither its red cell nor its caption.

        // ── هنش / ياردة / خبنة دبل ──
        _cell(
          context,
          275.8,
          211.7,
          329.9,
          231.2,
          _num(piece?.hinsh),
          size: 10.72,
        ),
        _cap(336.64, 232.16, 'هنش'),
        _cell(
          context,
          275.8,
          235.7,
          329.9,
          255.2,
          _num(piece?.yards),
          size: 10.72,
        ),
        _cap(336.64, 256.16, 'ياردة'),
        _cell(
          context,
          365.9,
          239.2,
          431.8,
          263.2,
          'خبنة دبل',
          size: 13.28,
          fill: (piece?.hasDoubleHabna ?? false) ? _blue : null,
          fg: (piece?.hasDoubleHabna ?? false) ? PdfColors.white : _ink,
        ),

        // ── طول الكبك ──
        _cell(context, 389.9, 203.2, 467.8, 227.2, m('L10') ?? ''),
        _cap(474.08, 214.24, 'طول الكبك'),

        // ── صف المقاسات السفلي الأفقي: تسمية فوق صندوقها ──
        _cell(context, 443.8, 239.2, 515.8, 263.2, m('L9') ?? ''),
        _cap(470.08, 236.64, measure('L9', 'طول الجبزور')),
        _cell(context, 515.8, 239.2, 587.8, 263.2, m('L8') ?? ''),
        _cap(555.20, 238.24, measure('L8', 'الخطوة')),
        _cell(context, 587.8, 239.2, 683.8, 263.2, m('L7') ?? ''),
        _cap(633.28, 236.64, measure('L7', 'وسط اليد')),
        _cell(context, 683.8, 239.2, 755.8, 263.2, m('L6') ?? ''),
        _cap(720.96, 236.64, measure('L6', 'تنزيلة اليد')),

        // ── شريط أسفل البطاقة: الباركود وتاريخ/رقم الطلب ثم البيان الأصفر ──
        _rect(23.8, 224.0, 245.9, 260.0, fill: PdfColors.white),
        if (subOrderNo != null)
          _barcode(51.36, 226.0, 160.0, 258.0, subOrderNo),
        if (subOrderNo != null)
          _cap(93.60, 288.48, subOrderNo, size: 16, bold: true),
        _cell(
          context,
          296.6,
          272.3,
          759.7,
          292.3,
          _clean(specs.notes) ?? '',
          fill: _yellow,
          align: pw.TextAlign.right,
        ),

        // ── صندوقا أسفل البطاقة: ملاحظة المستعجل وشريط «مستعجل» ──
        // عرض صندوق «مستعجل» صار نصف عرضه السابق، والفرق كله ذهب إلى مساحة الملاحظة.
        // The rush box is now half its former width, and the whole difference went to the note.
        // الملاحظة خانة `GIVING_IN`: لا معنى لها على فاتورة غير مستعجلة، فتبقى إطاراً فارغاً
        // بلون عادي. والشريط الأحمر لا يُرسم أصلاً إن لم تكن مستعجلة — لا مكان ولا نص.
        // The note is GIVING_IN: meaningless on an ordinary bill, so it stays an empty tinted
        // outline; and the red «مستعجل» strip is not drawn at all when the bill is not urgent.
        _cell(
          context,
          269.9,
          292.3,
          629.9,
          349.3,
          urgent ? _clean(header.urgentNote) ?? '' : '',
          size: 24,
          fill: urgent ? _red : _yellow,
          fg: urgent ? PdfColors.white : _ink,
        ),
        if (urgent) ...[
          _cell(
            context,
            629.9,
            299.2,
            761.9,
            359.2,
            'مستعجل',
            size: 40,
            fill: _red,
            fg: PdfColors.white,
          ),
          if (total > 1)
            _cap(641.88, 310.24, '$index', size: 10.72, color: PdfColors.white),
        ] else if (total > 1)
          // رقم بطاقة القماش بلا شريط أحمر: يُطبع بحبره العادي في موضعه نفسه
          // With no red strip to sit on, the fabric-card index prints in plain ink in its own place.
          _cap(641.88, 310.24, '$index', size: 10.72),

        // ── ختم أسفل البطاقة: تاريخ الفاتورة ومن طبعها ──
        _cap(120.16, 318.56, officialPrintStamp(header, printedBy), size: 12),
      ],
    ),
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
///
/// المحاذاة الأفقية تُمرَّر إلى `textAlign` وحده: نصّنا مُعرَب مسبقاً وباتجاه LTR، و`pw.Text`
/// يحاذي سطوره داخل `constraints.minWidth`، وهي صفر إن لم يُمرَّر له عرض مثبّت — فلا يحرّكه
/// `alignment` في `Container`. أما الرأسي فيُحسب بخط الأساس نفسه: مركز الخانة + 0.35 من حجم
/// الخط، لأن توسيط صندوق النص (ارتفاع السطر كاملاً) يهبط بالنص تحت حدّ الخانة السفلي.
/// Horizontal placement goes through `textAlign` only: our text is pre-shaped and LTR and
/// `pw.Text` aligns inside `constraints.minWidth`, so the cell hands it a tight width. Vertical
/// placement is an explicit baseline — cell centre + 0.35 × fontSize — because centring the em
/// box (full line height) dropped the text below the cell's bottom rule.
///
/// وأما الطويل من القيم فيُصغَّر خطّه حتى يسع الخانة كلها: القصّ كان يبتلع آخر الاسم
/// فيظهر ناقصاً، والنموذج الورقي يكتب الاسم كاملاً مهما طال.
/// A value wider than its cell now shrinks its own font until it fits: clipping used to swallow
/// the end of a name, while the paper form prints the name whole however long it is.
pw.Widget _cell(
  pw.Context context,
  double x0,
  double y0,
  double x1,
  double y1,
  String? text, {
  double size = 16,
  PdfColor? fill,
  PdfColor? fg,
  pw.TextAlign align = pw.TextAlign.center,
}) {
  const pad = 2.0;
  final w = X(x1) - X(x0);
  final h = Y(y1) - Y(y0);
  final shaped = pdfArabic(text ?? '');
  // الحجم يبدأ من حجم الأصل ويصغر بالقدر اللازم فقط — لا يكبر أبداً
  // It starts at the card's own size and only ever shrinks, by exactly as much as needed.
  final s = _fitFontSize(context, shaped, sz(size), w - 2 * pad);
  return pw.Positioned(
    left: X(x0),
    top: Y(y0),
    child: pw.SizedBox(
      width: w,
      height: h,
      // القص على حدود الخانة: القيمة الأعرض من خانتها تُقصّ عند حدّها، لا تزحف إلى جارها
      // Clipped at the cell edge: a value wider than its box is cut there, never bleeding into
      // the neighbouring cell.
      child: pw.ClipRect(
        child: pw.Stack(
          children: [
            // الإطار أو التعبئة أوّلاً، ثم النص فوقها
            // The rule or the fill first, the text on top of it.
            pw.Container(
              decoration: pw.BoxDecoration(
                color: fill,
                border: pw.Border.all(color: _ink, width: 0.5),
              ),
            ),
            pw.Positioned(
              left: pad,
              top: h / 2 + 0.35 * s - _baselineDrop * s,
              child: pw.SizedBox(
                width: w - 2 * pad,
                child: pw.Text(
                  shaped,
                  style: pw.TextStyle(
                    fontSize: s,
                    fontWeight: pw.FontWeight.bold,
                    color: fg ?? _ink,
                  ),
                  textDirection: kPdfShapedTextDirection,
                  textAlign: align,
                  softWrap: false,
                  // سطر واحد يُقص على حدود الخانة: الاسم الطويل لا يعبر حدّ جاره كما في النموذج الورقي
                  // One clipped line: a long value never spills over its neighbour's rule.
                  maxLines: 1,
                  overflow: pw.TextOverflow.clip,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// ─── قياس النص: من الخط نفسه، لا من تقدير بعدّ الحروف ─────────────────────────
// dart:pdf يحاذي ويقصّ بالنقاط الحقيقية للصور الاتصالّية، فأي حساب بعدد الحروف يخيب.
// القياس يُجرى على النص بعد `pdfArabic` نفسه، وعلى الخط المسجَّل في مستند الصفحة.
// dart:pdf aligns and clips by the real advance of the joined glyphs, so counting characters
// never works. The probe measures the exact string `pdfArabic` produced, with the very font
// the page's document registers.

/// أصغر حجم خط يُقبل داخل خانة — تحته لا يبقى للحرف معنى مقروء
/// The smallest font a cell may fall to; below it a glyph is no longer readable.
const double _minCellFontSize = 4.5;

/// عرض نص مُشكَّل بنقاطه الحقيقية عند حجم خط معيّن
/// The real point width of pre-shaped text at a given font size.
double _shapedWidth(pw.Context context, String shaped, double size) {
  final style = pw.Theme.of(context).defaultTextStyle.merge(
    pw.TextStyle(fontSize: size, fontWeight: pw.FontWeight.bold),
  );
  final font = style.font;
  if (font == null) return 0;
  return (font.getFont(context).stringMetrics(shaped) * size).width;
}

/// حجم خط يُناسب عرض الخانة: النسبة أوّلاً، ثم قياس يؤكد أن النص اتَّسع فعلاً —
/// لمسافات الكلمات أثر لا تحمله النسبة وحدها.
/// A font size that fits the cell: the ratio first, then a second measurement proves the text
/// really widened down, because word spacing is not carried by the ratio alone.
double _fitFontSize(
  pw.Context context,
  String shaped,
  double base,
  double avail,
) {
  if (shaped.isEmpty || avail <= 0) return base;
  var size = base;
  for (var attempt = 0; attempt < 4; attempt++) {
    final natural = _shapedWidth(context, shaped, size);
    if (natural <= avail || natural <= 0) return size;
    final next = size * avail / natural;
    size = next < _minCellFontSize ? _minCellFontSize : next;
    if (size == _minCellFontSize) return size;
  }
  return size;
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
    top: Y(baseline) - _baselineDrop * sz(size),
    child: pw.Text(
      pdfArabic(text),
      style: pw.TextStyle(
        fontSize: sz(size),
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
/// رقم الهوية الصالح كما وصل من القاعدة: الصفر والغياب لا يصيران رقماً مخترعاً.
/// A valid stored identity: zero and absence never become an invented number.
String? _idText(int? value) => value == null || value <= 0 ? null : '$value';

/// رقم الفاتورة كما تكتبه البطاقة الورقية: الرقم اليدوي إن وُجد، وإلا رقم الفاتورة وحده.
/// الوصف الكامل «15234 / 2026» أعرض من خانته فيُقصّ، والأصل يطبع الرقم مجرّداً.
/// The invoice number as the paper card writes it: the manual number when present, otherwise the
/// bill number alone. The full «15234 / 2026» label is wider than the cell and clipped, and the
/// legacy card prints the bare number there.
String? _invoiceNo(CuttingBillHeader header) {
  final manual = _clean(header.manualLabel);
  if (manual != null) return manual;
  return header.billNo > 0 ? '${header.billNo}' : null;
}

/// رقم مالي أو فراغ — بلا صلاحية المال لا يُطبع رقم أصلاً
/// A money figure or blank: without the money grant no figure prints at all.
String _moneyText(double? value) => value == null ? '' : tailoringNumber(value);

/// الصفر في هنش/ياردة لا يُطبع: الأصل يترك الخانة فارغة عند غيابه
/// Zero hides in hinsh/yards, as the original leaves those cells blank.
String _num(double? value) =>
    (value == null || value == 0) ? '' : tailoringNumber(value);

String? tailoringNumberOrNull(double? value) =>
    value == null ? null : tailoringNumber(value);

/// سطر أسفل البطاقة: تاريخ الفاتورة، لا تاريخ الطبع، ثم اسم من طبع.
/// The line at the card's foot: the INVOICE date — the print timestamp was the wrong figure to
/// carry there — and then whoever printed the card.
///
/// اسم المستخدم يصل من أوراكل بايتات Windows-1256، فتشكيل العربية وحده لا يصلح ترميزاً فاسداً
/// قبله: بلا `ArabicEncodingUtils.fix` تظهر «ÇÑÔåäÇ» بدل الاسم العربي الصحيح.
/// The printer's name arrives from Oracle as Windows-1256 bytes, and shaping cannot repair an
/// encoding already broken upstream: without the fix it prints as mojibake instead of a name.
String officialPrintStamp(CuttingBillHeader header, String? printedBy) {
  final date = _clean(header.date);
  if (date == null) return '';
  final raw = _clean(printedBy) ?? _clean(header.printedBy) ?? '';
  final by = _clean(ArabicEncodingUtils.fix(raw));
  return by == null ? date : '$date  $by';
}

/// تبيض القيمة: الفراغ والشرطة يصيران نصاً فارغاً — لا اختلاق في البطاقة
/// Blanks and dashes collapse to nothing: the card never invents a value.
String? _clean(String? value) {
  final text = (value ?? '').trim();
  if (text.isEmpty || text == '—') return null;
  return text;
}
