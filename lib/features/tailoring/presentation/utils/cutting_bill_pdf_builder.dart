import 'dart:typed_data';

// import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/utils/report_pdf_arabic.dart';
import '../../../../core/utils/report_pdf_fonts.dart';
import '../../../../core/utils/report_pdf_grid.dart';
import '../../../../core/utils/report_pdf_letterhead.dart';
import '../../../../core/utils/report_pdf_page.dart';
import '../../data/models/cutting_bill_detail_model.dart';
import '../../data/models/cutting_bill_summary_model.dart';
// import '../../data/models/cutting_model_item.dart';
// import '../../data/models/cutting_piece_item.dart';
import '../../data/models/tailoring_parse.dart';

/// قالب «النموذج التفصيلي»: مستند A4 للتصدير والطباعة، لا نسخة من الشاشة.
/// The "detailed" template: an A4 export/print document, not a screenshot of the screen.
///
/// بُني من الصفر على الوحدات المشتركة للتقارير (`report_pdf_grid` + `report_pdf_page`)
/// لا على جداول مكتوبة باليد: فتُصبح كل خانة سطراً واحداً يصغر خطّه ليدخل بدل أن
/// يلتفّ أو يُقصّ، وتبقى عروض الأعمدة محسوبة مرة واحدة في الرأس والقيم والمجاميع.
/// It is rebuilt on the shared report modules instead of hand-written tables, so every cell
/// is one shrink-to-fitted line and the column widths are computed once for head, values and
/// totals alike.
///
/// ترتيب المستند: شريط الإلحاح (عند الحاجة فقط) ← بيانات الفاتورة ← العميل ← الدفع ←
/// قسم مستقل لكل موديل (مقاساته ومواصفاته وأقمشته) ← المجاميع ← التوقيعات.
/// Document order: the urgency ribbon (only when urgent) → bill identity → customer → payment
/// → one section per model (its measurements, specs and fabrics) → totals → signatures.
///
/// كتلة الدفع لا تُطبع إطلاقاً إذا وصلت `null`: الحجب قرار الخادم لا الواجهة، والطباعة
/// ليست طريقاً حوله. والفارغ يبقى فارغاً — لا شرطة على خانة ولا قيمة مخترَعة.
/// The payment block never prints when the server sent `null`: the block is the server's
/// decision and printing is not a way around it. And a blank stays blank — no dash on an
/// empty field, no invented value.
Future<Uint8List> buildCuttingBillPdf({
  required ReportLetterheadInfo letterhead,
  required CuttingBillDetail detail,
  String? currency,
  String? printedBy,
}) async {
  final theme = await ReportPdfFonts.theme();
  final doc = pw.Document(theme: theme);
  final logo = await loadPdfLetterheadLogo(height: 46);

  doc.addPage(
    pw.MultiPage(
      // سقف صفحات صريح: فاتورة بموديلات وأقمشة كثيرة تتجاوز العشرين الافتراضية
      // An explicit ceiling: a bill with many models beats the default twenty.
      maxPages: kReportPdfMaxPages,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(kBillPageMargin),
      textDirection: pw.TextDirection.rtl,
      header: (context) => buildReportPdfHeader(
        letterhead: letterhead,
        title: 'فاتورة تفصيل',
        logo: logo,
        metaSection: _headerMeta(detail, printedBy),
      ),
      footer: (context) => buildReportPdfFooter(context, currency: currency),
      build: (context) => _documentBody(detail),
    ),
  );

  return doc.save();
}

// ─── المقاسات المشتركة للورقة ──────────────────────────────────────────────────

/// هامش الصفحة — رقم واحد يُستخدم للورقة ولحساب العرض، لا يُكرَّر في موضعين
/// The page margin: one number used both by the page and by the width maths.
const double kBillPageMargin = 24;

/// العرض المتاح للمحتوى بعد الهامشين: المقياس الذي تُحسب عليه كل الأعمدة
/// The width left after both margins — the measure every column width is computed from.
final double kBillContentWidth =
    pdfGridContentWidth(PdfPageFormat.a4, sideMargin: kBillPageMargin);

/// الإلحاح وحده هو من يُلبس المستند أحمر: فاتورة عادية لا تعرف هذا اللون إطلاقاً
/// Only urgency puts red on the sheet; an ordinary bill never meets this colour.
const PdfColor _rushRed = ReportPdfColors.dangerRed;
const PdfColor _rushInk = PdfColors.white;

// ─── رأس الصفحة: سطر تعريف مختصر ──────────────────────────────────────────────

/// شريط التعريف تحت عنوان التقرير: العميل والتاريخ والحالة والطابع — بصيغة الشاشة نفسها
/// The identity line under the report title: customer, date, stage and printer, worded as
/// the screen words them.
pw.Widget _headerMeta(CuttingBillDetail detail, String? printedBy) {
  final header = detail.header;

  return pdfStatsStrip(
    title: '',
    compact: true,
    fields: [
      PdfStatBox('الفاتورة', header.referenceLabel, emphasis: true),
      PdfStatBox('التاريخ', _dash(header.date)),
      PdfStatBox('العميل', _dash(header.custName)),      
    ],
  );
}

// ─── جسم المستند ───────────────────────────────────────────────────────────────

/// يبني ترتيب الأقسام كلها، مع فراغ محسوب بين قسم وآخر
/// Builds every section in order, with a measured gap between them.
List<pw.Widget> _documentBody(CuttingBillDetail detail) {
  final header = detail.header;

  return [
    if (header.urgent) _rushRibbon(header),
    ..._section('بيانات الفاتورة', _identityFields(detail)),
    ..._section('العميل والدفع : \t ${detail.header.custName} \t${detail.header.custNo} ', _customerFields(detail, detail.payment)),
    // if (detail.payment != null)
    //   ..._section('تفاصيل الدفع', _paymentFields(detail.payment!)),
    if (detail.models.isEmpty)
      ..._section('الموديلات', [_emptyNote('لا توجد موديلات على هذه الفاتورة')])
    else
      ..._section('الموديلات والقطع: ',[_fabricsGrid(detail)]),
    // ..._section('المجاميع', _totalsFields(detail)),
    pw.SizedBox(height: 6),
    pdfSignatures(),
  ];
}

/// شريط الإلحاح: يظهر فقط حين تكون الفاتورة مستعجلة، ويحمل ملاحظتها إن كانت
/// The urgency ribbon: printed only for a rush bill, carrying its note when there is one.
pw.Widget _rushRibbon(CuttingBillHeader header) {
  final note = _cleanText(header.urgentNote);

  return pw.Container(
    margin: const pw.EdgeInsets.only(bottom: 10),
    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    decoration: pw.BoxDecoration(
      color: _rushRed,
      borderRadius: pw.BorderRadius.circular(3),
    ),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Text(
          pdfArabic('مستعجل'),
          style: pw.TextStyle(
            fontSize: 12,
            fontWeight: pw.FontWeight.bold,
            color: _rushInk,
          ),
          textDirection: kPdfShapedTextDirection,
        ),
        if (note != null) ...[
          pw.SizedBox(width: 10),
          pw.Expanded(
            child: pw.Text(
              pdfArabic(note),
              style: pw.TextStyle(fontSize: 9, color: _rushInk),
              textDirection: kPdfShapedTextDirection,
              textAlign: pw.TextAlign.right,
            ),
          ),
        ],
      ],
    ),
  );
}

/// عنوان قسم + محتواه + فراغ بعده — الوحدة البنائية لكل أقسام المستند
/// A section head, its content and the trailing gap — the building block of the sheet.
List<pw.Widget> _section(String title, List<pw.Widget> content) {
  return [
    pw.Container(
      width: kBillContentWidth,      
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
      decoration: pw.BoxDecoration(
        color: ReportPdfColors.headerBg,
        borderRadius: const pw.BorderRadius.vertical(
          top: pw.Radius.circular(3),
        ),
      ),
      child: pw.Text(
        pdfArabic(title),
        style: pw.TextStyle(
          fontSize: 8.5,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.white,
        ),
        textAlign:pw.TextAlign.right,
        textDirection: kPdfShapedTextDirection,
      ),
    ),
    ...content,
    pw.SizedBox(height: 12),
  ];
}

// ─── حقول الأقسام ──────────────────────────────────────────────────────────────

/// بيانات الفاتورة: الهوية والنوع والتسليم — لا رقم مالي هنا فهو في قسم الدفع
/// Bill identity: number, dates, kind and delivery. No figures here; those are payment's.
List<pw.Widget> _identityFields(CuttingBillDetail detail) {
  final header = detail.header;

  return _fieldBlocks([
    ('رقم الفاتورة', header.referenceLabel),
    ('الرقم اليدوي', header.manualLabel),
    ('تاريخ الفاتورة', _dash(header.date)),
    ('نوع الفاتورة', _dash(cuttingBillKindName(header.billKind))),        
    ('تاريخ التسليم', _dash(header.handingDate)),    
    ('البيان', _dash(header.details)),
    ('أنشأها', _dash(header.createdBy)),    
  ]);
}

/// بيانات العميل والدفع في قسم واحد كما أراده المستخدم: الهاتف ثم المجاميع الثلاثة.
/// The customer and money in the single section the owner asked for: phone, then the figures.
///
/// الدفع `null` حالة حقيقية لا مستحيلة: بلا صلاحية `tailoring.payments_view` لا تصل الكتلة
/// أصلاً، فـ`!` هنا كانت تُسقط الطباعة كلها بـ«Null check operator». الآن تُطبع الخانات
/// فارغة — لا رقم مخترَع ولا مستند ميّت. والطباعة ليست طريقاً حول قرار الخادم.
/// A null payment is real, not hypothetical: without `tailoring.payments_view` the server
/// never sends the block, and the `!` used to kill the whole document with "Null check
/// operator". The cells now print blank — no invented figure, no dead document.
List<pw.Widget> _customerFields(
  CuttingBillDetail detail,
  CuttingBillPayment? payment,
) {
  final header = detail.header;

  // المتبقي بحساب المستخدم نفسه: الإجمالي ناقص المدفوع — لا بمتبقّي الخادم
  // The owner's own arithmetic for the balance: total minus paid, not the server's figure.
  final remaining = payment == null
      ? null
      : (payment.total ?? 0).abs() - (payment.paid ?? 0).abs();

  return _fieldBlocks([
    // ('العميل', _dash(header.custName)),
    // ('رقم العميل', _numOrNull(header.custNo)),    
    ('الهاتف', _dash(tailoringJoin([header.telNo1, header.telNo2], separator: ' / '))),        
    ('الإجمالي', _money(payment?.total)),    
    ('المدفوع', _money(payment?.paidTotal)),    
    ('المتبقي', _money(remaining)),
  ]);
}

/// تفاصيل الدفع: المجاميع ثم الرصيد بطريقة السند — كلها من كتلة الخادم المحجوبة أصلاً
/// Payment: the figures, then the balance and the settlement, all from the gated block.
// List<pw.Widget> _paymentFields(CuttingBillPayment payment) {
//   return _fieldBlocks([
    
//   ]);
// }

/// قسم موديل واحد: رأسه ثم مقاساته ثم مواصفاته ثم أقمشته — كالشاشة تماماً
/// One model's section: its head, measurements, specifications and fabrics — as the screen.
// List<pw.Widget> _modelSection(CuttingBillDetail detailmodel) {
  // final head = <(String, String)>[    
  //   // المستفيد الفارغ هو العميل نفسه: الموديل له لا لغيره (نفس قاعدة الشاشة)
  //   // An empty beneficiary IS the customer — the model belongs to him (the screen's rule).
  //   ('المستفيد', _dash(model.beneficiary ?? detail.header.custName)),    
  //   ('القطع', '${model.piecesCount}'),    
  // ];

  // return [
    // ..._section('القطع ',[_fabricsGrid(detail)]),
    // if (measures.isNotEmpty)
    //   ..._section('مقاسات موديل ${model.seqNo}', _fieldBlocks(measures)),
    // if (specs.isNotEmpty)
    //   ..._section('مواصفات موديل ${model.seqNo}', _fieldBlocks(specs)),
    // if (model.pieces.isNotEmpty)
    //   ..._section('أقمشة موديل ${model.seqNo}', [_fabricsGrid(model)]),
  // ];
// }

/// المجاميع: عدد الموديلات والقطع دائماً، والمال فقط إذا وصل من الخادم
/// Totals: models and pieces always; money only when the server sent it.
// List<pw.Widget> _totalsFields(CuttingBillDetail detail) {
//   final pieces = detail.models
//       .map((m) => m.piecesCount)
//       .fold<int>(0, (a, b) => a + b);

//   final fields = <(String, String)>[
//     ('عدد الموديلات', '${detail.models.length}'),
//     ('عدد القطع', '$pieces'),
//     ('موديلات مُسلَّمة', '${_deliveredCount(detail)}'),
//   ];

//   final payment = detail.payment;
//   if (payment != null) {
//     fields.addAll([
//       ('الإجمالي', _money(payment.total)),
//       ('الصافي', _money(payment.net)),
//       ('المدفوع', _money(payment.paidTotal)),
//       (payment.balanceLabel, payment.remaining == null
//           ? '—'
//           : _money(payment.remaining!.abs())),
//     ]);
//   }

//   return _fieldBlocks(fields);
// }

// ─── الشبكة: تسميات فوق قيمها، ومنطقها اليمين ثم اليسار ────────────────────────

/// يحوّل قائمة (تسمية، قيمة) إلى كتل: كل كتلة صف تسميات ثم صف قيمه.
/// Turns label/value pairs into blocks: one caption row, then the row it belongs to.
///
/// الأعمدة والقيم تُعكس معاً لأن `pw.Table` يرسم يسار→يمين دائماً: فالتسمية الأولى
/// تجلس أقصى اليمين تحتها قيمتها مباشرة — لا انزياح بين رأس وقيمة.
/// Columns AND values are reversed together, because `pw.Table` always draws left→right:
/// the first caption sits at the far right with its own value directly under it — a caption
/// can never drift over another field's figure.
List<pw.Widget> _fieldBlocks(
  List<(String label, String value)> fields, {
  int perRow = 4,
}) {
  if (fields.isEmpty) return [_emptyNote('لا بيانات في هذا القسم')];

  final blocks = <pw.Widget>[];
  for (var start = 0; start < fields.length; start += perRow) {
    final end = (start + perRow).clamp(0, fields.length);
    final slice = fields.sublist(start, end);

    blocks.add(
      pdfReportGrid(
        width: kBillContentWidth,
        // العكس معاً: التسمية الأولى أقصى اليمين وتحتها قيمتها مباشرة
        // Reversed together: the first caption sits at the far right over its own value.
        columns: [
          for (final field in slice.reversed)
            PdfGridColumn(label: field.$1),
        ],
        rows: [
          [for (final field in slice.reversed) field.$2],
        ],
      ),
    );
  }

  // الكتلة الأخيرة تُغلق سفلياً فقط، والبقية تلتصق بها لتبدو جدولاً واحداً
  // Only the last block closes its bottom edge; the rest glue onto it as one table.
  return blocks;
}

/// جدول أقمشة الموديل: صف لكل قطعة بأعمدة الشاشة نفسها
/// The model's fabrics: one row per piece, on the screen's own columns.
pw.Widget _fabricsGrid(CuttingBillDetail detail) {
  final columns = <PdfGridColumn>[
    PdfGridColumn(label: 'الرقم', weight: 0.8),
    PdfGridColumn(label: 'الموديل', weight: 0.7),
    PdfGridColumn(label: 'المستفيد', weight: 2.1),
    PdfGridColumn(label: 'القماش', weight: 2.1),
    // العرض من MULTI_CLOTHS والنوع احتياط — نفس تسلسل الشاشة، لا تخمين أحدهما
    // Width comes from MULTI_CLOTHS with the cloth type as fallback, exactly as the screen.    
    PdfGridColumn(label: 'اللون', weight: 0.5),
    PdfGridColumn(label: 'هنش', numeric: true, weight: 0.5),
    PdfGridColumn(label: 'يارد', numeric: true, weight: 0.5),
    PdfGridColumn(label: 'القصّاص', weight: 1.6),
    PdfGridColumn(label: 'الخيّاط', weight: 1.6),
    PdfGridColumn(label: 'السعر', numeric: true, weight: 0.9),
    PdfGridColumn(label: 'المرحلة', weight: 1.4),
  ];

  final rows = <List<String>>[
    for (final model in detail.models)    
      ...[for (final piece in model.pieces)
        [
          '${piece.ohdId}',
          _dash(model.typeName),  
          _dash(model.beneficiary??detail.header.custName),  
          _dash(piece.clothName),        
          _dash(piece.colorText ?? _numOrNull(piece.colorNo)),
          _dash(tailoringNumber(piece.hinsh)),
          _dash(tailoringNumber(piece.yards)),
          _dash(piece.cutterName),
          // «غير مسند» بدل «لا يوجد» الحرفية القادمة من النظام القديم
          // "غير مسند", not the legacy literal "لا يوجد".
          piece.hasTailor ? _dash(piece.tailorName) : 'غير مسند',
          // الصفر سعرٌ غير مسجّل لا صفرُ مبلغ، فيُطبع فارغاً كما على الشاشة
          // A zero price is an unrecorded price, so it prints blank like the screen.
          (piece.price ?? 0) == 0 ? '—' : _money(piece.price),
          piece.stage.label,
      ] ]   
  ];

  return pdfReportGrid(
    width: kBillContentWidth,
    columns: columns.reversed.toList(growable: false),
    rows: [      
        for (final row in rows) row.reversed.toList(growable: false),
    ],
  );
}

/// موديل مُسلَّم بالكامل: أدنى مراحل قطعه هو التسليم، فلا يُحسب قبل آخر قطعة
/// A fully delivered model: its lowest piece stage is delivery, so none counts early.
// int _deliveredCount(CuttingBillDetail detail) => detail.models
//     .where((m) => m.stage == CuttingPieceStage.delivered)
//     .length;

// ─── قراءات العرض ──────────────────────────────────────────────────────────────

/// حالة الفاتورة من قاموس ORDSTATE، وخلفها علم التسليم كما تعرضه الشاشة
/// The stage from the ORDSTATE dictionary, falling back to the delivery flag.
// String _stageLabel(CuttingBillHeader header) {
//   final named = _cleanText(header.ordsName);
//   if (named != null) return named;
//   return header.handingDone ? 'تم التسليم' : 'قيد التنفيذ';
// }

/// قيمة نصية أو شرطة — مطابقةً لنص الشاشة حرفياً في البطاقات
/// A text or a dash, byte-for-byte what the on-screen cards print.
String _dash(String? value) => _cleanText(value) ?? '—';

/// رقم معرّف أو شرطة (بلا تنسيق آلاف: هذه أكواد لا مبالغ)
/// An identifier or a dash — plain, because these are codes, not amounts.
String _numOrNull(int? value) => value == null ? '—' : '$value';

/// مبلغ منسّق أو شرطة: الصفر مبلغٌ حقيقي فيُطبع «0»
/// A formatted amount, or a dash. Zero IS an amount here, so it prints as 0.
String _money(double? value) => value == null ? '—' : tailoringNumber(value);

/// تبيض النص: الفراغ يصبح null، والشرطة القادمة من القاعدة لا تُحسب قيمة
/// Blanks collapse to null; a stored dash is not a value either.
String? _cleanText(String? value) {
  final text = (value ?? '').trim();
  if (text.isEmpty || text == '—') return null;
  return text;
}

/// ملاحظة قسم فارغ — لا جدول بلا سطور ولا صمت بلا تفسير
/// A note for an empty section: never a headless table, never a silent blank.
pw.Widget _emptyNote(String text) {
  return pw.Container(
    width: kBillContentWidth,
    padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: ReportPdfColors.border, width: 0.6),
      borderRadius: pw.BorderRadius.circular(3),
    ),
    child: pw.Text(
      pdfArabic(text),
      style: const pw.TextStyle(
        fontSize: 8,
        color: ReportPdfColors.subtleText,
      ),
      textDirection: kPdfShapedTextDirection,
    ),
  );
}
