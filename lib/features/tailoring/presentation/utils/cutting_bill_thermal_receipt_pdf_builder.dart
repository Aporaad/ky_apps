import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/utils/report_pdf_arabic.dart';
import '../../../../core/utils/report_pdf_fonts.dart';
import '../../data/models/cutting_bill_detail_model.dart';
import '../../data/models/cutting_bill_summary_model.dart';
import '../../data/models/tailoring_create_models.dart';
import '../../data/models/tailoring_parse.dart';

/// مقاس ورق طابعة الكاشير الحراري — 80مم أو 58مم.
/// The thermal cashier paper size — 80mm or 58mm.
enum ThermalPaperSize {
  mm80(
    '80 مم',
    widthMm: 80,
    marginMm: 3.0,
    bodySize: 8.0,
    titleSize: 10.0,
    smallSize: 6.8,
  ),
  mm58(
    '58 مم',
    widthMm: 58,
    marginMm: 2.2,
    bodySize: 6.4,
    titleSize: 8.0,
    smallSize: 5.6,
  );

  const ThermalPaperSize(
    this.label, {
    required this.widthMm,
    required this.marginMm,
    required this.bodySize,
    required this.titleSize,
    required this.smallSize,
  });

  /// الاسم المعروض في القوائم / the label shown in menus.
  final String label;
  final double widthMm;
  final double marginMm;
  final double bodySize;
  final double titleSize;
  final double smallSize;
}

/// الإعداد الثابت الافتراضي لمقاس ورق الكاشير — 80مم، والخيار 58مم متاح صراحةً.
/// The fixed default thermal paper size — 80mm, with 58mm as an explicit option.
const ThermalPaperSize kThermalReceiptDefaultSize = ThermalPaperSize.mm80;

/// سطر واحد في جدول سند الكاشير: موديل ومستفيد وعدد وإجمالي.
/// One line in the cashier receipt table: model, beneficiary, count and total.
class ThermalReceiptLine {
  final String modelName;
  final String beneficiary;
  final int qty;
  final double total;

  const ThermalReceiptLine({
    required this.modelName,
    required this.beneficiary,
    required this.qty,
    required this.total,
  });
}

/// بيانات سند الكاشير — مستقلة عن مصدرها، تُبنى من تفصيل محفوظ أو من مسودة النموذج.
/// The cashier receipt data — independent of its source, built from a stored bill
/// detail or from the form draft.
class ThermalReceiptData {
  final String companyName;
  final String companyAddress;
  final String companyPhone;
  final int billNo;
  final int year;
  final int? manualBillNo;
  final String billKindName;
  final DateTime billTime;
  final String customerName;
  final List<ThermalReceiptLine> lines;
  final double finalTotal;
  final String employeeName;
  final DateTime printedAt;

  const ThermalReceiptData({
    required this.companyName,
    required this.companyAddress,
    required this.companyPhone,
    required this.billNo,
    required this.year,
    this.manualBillNo,
    required this.billKindName,
    required this.billTime,
    required this.customerName,
    required this.lines,
    required this.finalTotal,
    required this.employeeName,
    required this.printedAt,
  });

  /// رقم الفاتورة المطبوع: الرقم اليدوي إن وُجد، وإلا «الرقم / السنة».
  /// The printed invoice number: the manual number when present, else "no / year".
  String get invoiceLabel =>
      manualBillNo != null ? '$manualBillNo' : '$billNo/$year';

  /// من تفصيل فاتورة محفوظة (شاشة الاستعراض ومساحة الاعتماد).
  /// From a stored bill detail (the view screen and the approval workspace).
  factory ThermalReceiptData.fromDetail({
    required CuttingBillDetail detail,
    required ReportLetterheadInfo letterhead,
    String? employeeName,
    DateTime? printedAt,
  }) {
    final header = detail.header;
    final lines = <ThermalReceiptLine>[
      for (final model in detail.models)
        ThermalReceiptLine(
          modelName: _stripThobWord(model.displayName),
          beneficiary: model.beneficiary?.trim() ?? header.custName,
          qty: model.piecesCount > 0 ? model.piecesCount : model.qty,
          total: model.pieces.fold<double>(
            0,
            (sum, piece) => sum + (piece.price ?? 0),
          ),
        ),
    ];
    final sumModels = lines.fold<double>(0, (sum, line) => sum + line.total);
    final payment = detail.payment;
    final finalTotal = payment?.total ?? payment?.net ?? sumModels;

    return ThermalReceiptData(
      companyName: letterhead.nameAr,
      companyAddress: letterhead.addressAr,
      companyPhone: letterhead.phoneNumbers,
      billNo: header.billNo,
      year: header.year,
      manualBillNo: header.manualBillNo,
      billKindName: cuttingBillKindName(header.billKind) ?? '—',
      billTime:
          header.rawDate ??
          _parseBillDate(header.date) ??
          (printedAt ?? DateTime.now()),
      customerName:
          header.custName.trim().isEmpty ? '—' : header.custName.trim(),
      lines: lines,
      finalTotal: finalTotal,
      employeeName: _cleanName(employeeName),
      printedAt: printedAt ?? DateTime.now(),
    );
  }

  /// من مسودة النموذج — نافذة نجاح الإنشاء/التعديل بعد الحفظ.
  /// From the form draft — the create/edit success window after saving.
  factory ThermalReceiptData.fromDraft({
    required ReportLetterheadInfo letterhead,
    required int billNo,
    required int year,
    int? manualBillNo,
    int? billKind,
    required String customerName,
    required List<TailoringModelDraft> models,
    required double total,
    String Function(TailoringModelDraft model)? modelLabel,
    String? employeeName,
    DateTime? printedAt,
    DateTime? billTime,
  }) {
    return ThermalReceiptData(
      companyName: letterhead.nameAr,
      companyAddress: letterhead.addressAr,
      companyPhone: letterhead.phoneNumbers,
      billNo: billNo,
      year: year,
      manualBillNo: manualBillNo,
      billKindName: cuttingBillKindName(billKind) ?? '—',
      billTime: billTime ?? DateTime.now(),
      customerName: customerName.trim().isEmpty ? '—' : customerName.trim(),
      lines: <ThermalReceiptLine>[
        for (final model in models)
          ThermalReceiptLine(
            modelName: _stripThobWord(modelLabel?.call(model) ?? 'موديل'),
            beneficiary: model.beneficiary.trim(),
            qty: model.pieces.length,
            total: model.total,
          ),
      ],
      finalTotal: total,
      employeeName: _cleanName(employeeName),
      printedAt: printedAt ?? DateTime.now(),
    );
  }
}

String _cleanName(String? name) {
  final text = (name ?? '').trim();
  return text.isEmpty ? '—' : text;
}

/// إزالة كلمة «ثوب» المنفردة من اسم الموديل (طلب المستخدم).
/// Remove the standalone word «ثوب» from the model name (user request).
String _stripThobWord(String? name) {
  final text = (name ?? '').trim();
  if (text.isEmpty) return text;
  final cleaned =
      text
          .replaceAll(RegExp(r'(^|\s)ثوب(?=\s|$)'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .replaceAll(RegExp(r'^[\s·\-—,]+|[\s·\-—,]+$'), '')
          .trim();
  return cleaned.isEmpty ? text : cleaned;
}

/// تنسيق التاريخ والوقت بالصيغة المطلوبة: YYYY-MM-DD HH:MM.
/// Format date and time in the required shape: YYYY-MM-DD HH:MM.
String formatThermalDateTime(DateTime value) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${value.year}-${two(value.month)}-${two(value.day)} '
      '${two(value.hour)}:${two(value.minute)}';
}

/// قراءة تاريخ نصي قد يصل بصيغة العرض DD/MM/YYYY أو ISO.
/// Read a text date that may arrive as the display shape DD/MM/YYYY or ISO.
DateTime? _parseBillDate(String? text) {
  final raw = (text ?? '').trim();
  if (raw.isEmpty) return null;
  final iso = DateTime.tryParse(raw);
  if (iso != null) return iso;
  final parts = raw.split(' ').first.split('/');
  if (parts.length != 3) return null;
  final day = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final year = int.tryParse(parts[2]);
  if (day == null || month == null || year == null) return null;
  return DateTime(year, month, day);
}

String _money(double value) => tailoringNumber(value, decimals: 2);

// ─── تقدير عرض النص للتغليف اليدوي ────────────────────────────────────────────
// لا نعتمد على التفاف المحرك: ارتفاع الصفحة يُحسب مسبقاً لقصّ الورقة عند آخر
// سطر، فكل سطر يُغلَّف هنا ويُرسم داخل ارتفاع ثابت معروف.
// We do not rely on the engine's wrapping: the page height is pre-computed so the
// paper ends at the last line, so every line wraps here and renders at a known height.

double _charWidth(String ch, double fontSize, {bool bold = false}) {
  final code = ch.codeUnitAt(0);
  double factor;
  if (ch == ' ') {
    factor = 0.30;
  } else if (code >= 0x30 && code <= 0x39) {
    factor = 0.56;
  } else if ((code >= 0x41 && code <= 0x5A) || (code >= 0x61 && code <= 0x7A)) {
    factor = 0.60;
  } else if (code >= 0x0600 && code <= 0x06FF) {
    factor = 0.58;
  } else if (code >= 0xFB50 && code <= 0xFEFF) {
    factor = 0.60;
  } else {
    factor = 0.42;
  }
  return fontSize * factor * (bold ? 1.05 : 1);
}

double _textWidth(String text, double fontSize, {bool bold = false}) {
  var width = 0.0;
  for (final rune in text.runes) {
    width += _charWidth(String.fromCharCode(rune), fontSize, bold: bold);
  }
  return width;
}

List<String> _wrapText(
  String text,
  double maxWidth,
  double fontSize, {
  bool bold = false,
}) {
  final out = <String>[];
  for (final paragraph in text.split('\n')) {
    final words = paragraph.split(' ').where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) {
      out.add('');
      continue;
    }
    final spaceWidth = _charWidth(' ', fontSize, bold: bold);
    var current = '';
    var currentWidth = 0.0;
    for (final word in words) {
      final wordWidth = _textWidth(word, fontSize, bold: bold);
      if (current.isEmpty) {
        current = word;
        currentWidth = wordWidth;
      } else if (currentWidth + spaceWidth + wordWidth <= maxWidth) {
        current = '$current $word';
        currentWidth += spaceWidth + wordWidth;
      } else {
        out.add(current);
        current = word;
        currentWidth = wordWidth;
      }
    }
    out.add(current);
  }
  return out;
}

pw.TextStyle _style(double size, {bool bold = false}) => pw.TextStyle(
  fontSize: size,
  fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
);

/// بناء ملف PDF لسند الكاشير الحراري بمقاس الورقة المختار.
/// Build the thermal cashier receipt PDF for the chosen paper size.
Future<Uint8List> buildCuttingBillThermalReceiptPdf({
  required ThermalReceiptData data,
  ThermalPaperSize size = kThermalReceiptDefaultSize,
}) async {
  final theme = await ReportPdfFonts.theme();
  final width = size.widthMm * PdfPageFormat.mm;
  final margin = size.marginMm * PdfPageFormat.mm;
  final contentWidth = width - margin * 2;

  final blocks = <pw.Widget>[];
  var contentHeight = 0.0;

  final gap = pw.SizedBox(height: size.bodySize * 0.6);
  final gapHeight = size.bodySize * 0.6;

  void addGap() {
    blocks.add(gap);
    contentHeight += gapHeight;
  }

  void addLine(
    String text, {
    double? fontSize,
    bool bold = false,
    pw.TextAlign align = pw.TextAlign.right,
    bool gapAfter = false,
  }) {
    final fs = fontSize ?? size.bodySize;
    final lineHeight = fs * 1.8;
    final wrapped = _wrapText(text, contentWidth, fs, bold: bold);
    for (final line in wrapped) {
      blocks.add(
        pw.SizedBox(
          height: lineHeight,
          child: pw.Text(
            pdfArabic(line),
            style: _style(fs, bold: bold),
            textDirection: kPdfShapedTextDirection,
            textAlign: align,
            maxLines: 1,
            softWrap: false,
          ),
        ),
      );
      contentHeight += lineHeight;
    }
    if (gapAfter) {
      addGap();
    }
  }

  final separator = '=' * (size == ThermalPaperSize.mm80 ? 30 : 22);

  // ── الترويسة / the header ──
  addLine(
    data.companyName,
    fontSize: size.titleSize,
    bold: true,
    align: pw.TextAlign.center,
  );
  addLine(data.companyAddress, align: pw.TextAlign.center);
  addLine('هاتف: ${data.companyPhone}', align: pw.TextAlign.center);
  addLine(separator, align: pw.TextAlign.center);
  addGap();
  addLine(
    'سند إثبات فاتورة تفصيل ${data.billKindName}',
    bold: true,
    align: pw.TextAlign.center,
  );

  // ── بيانات الفاتورة / the invoice identity ──
  addLine('رقم الفاتورة: ${data.invoiceLabel}', align: pw.TextAlign.center);
  // addLine(
  //   'فاتورة: ${data.billKindName} ,رقم : ${data.invoiceLabel}',
  //   align: pw.TextAlign.center,
  // );
  addLine('التاريخ: ${formatThermalDateTime(data.billTime)}');
  addLine('العميل: ${data.customerName}');
  addGap();

  // ── جدول الموديلات / the models table ──
  const headers = ['الموديل', 'المستفيد', 'العدد', 'الإجمالي'];
  const weights = [0.8, 2.1, 0.5, 0.95];
  const totalWeight = 4.35;
  final widths = [for (final w in weights) (w / totalWeight) * contentWidth];
  final padH = size == ThermalPaperSize.mm80 ? 2.0 : 1.2;
  final padV = size == ThermalPaperSize.mm80 ? 2.2 : 1.5;
  final cellSize = size.bodySize;
  final cellLineHeight = cellSize * 1.7;

  final rows = <(List<String>, bool)>[
    (headers, true),
    for (final line in data.lines)
      (
        [line.modelName, line.beneficiary, '${line.qty}', _money(line.total)],
        false,
      ),
  ];

  pw.TableRow buildRow(List<String> cells, bool bold) {
    final built = <pw.Widget>[];
    var maxLines = 1;
    for (var i = 0; i < cells.length; i++) {
      final wrapped = _wrapText(
        cells[i],
        widths[i] - padH * 2,
        cellSize,
        bold: bold,
      );
      if (wrapped.length > maxLines) maxLines = wrapped.length;
      built.add(
        pw.Padding(
          padding: pw.EdgeInsets.symmetric(vertical: padV, horizontal: padH),
          child: pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              for (final line in wrapped)
                pw.SizedBox(
                  height: cellLineHeight,
                  child: pw.Text(
                    pdfArabic(line),
                    style: _style(cellSize, bold: bold),
                    textDirection: kPdfShapedTextDirection,
                    textAlign: pw.TextAlign.center,
                    maxLines: 1,
                    softWrap: false,
                  ),
                ),
            ],
          ),
        ),
      );
    }
    contentHeight += maxLines * cellLineHeight + padV * 2;
    return pw.TableRow(children: built.reversed.toList());
  }

  final reversedWidths = widths.reversed.toList();
  blocks.add(
    pw.Table(
      border: pw.TableBorder.all(color: PdfColors.black, width: 0.4),
      columnWidths: {
        for (var i = 0; i < reversedWidths.length; i++)
          i: pw.FixedColumnWidth(reversedWidths[i]),
      },
      children: [for (final row in rows) buildRow(row.$1, row.$2)],
    ),
  );
  addGap();

  // ── الإجمالي والختام / the total and the closing lines ──
  addLine(
    'الإجمالي النهائي: ${_money(data.finalTotal)}',
    fontSize: size.bodySize + 0.8,
    bold: true,
  );
  addGap();
  addLine(separator, align: pw.TextAlign.center);
  addLine('شكرًا لزيارتكم', bold: true, align: pw.TextAlign.center);
  addLine(
    'هذا السند يعتبر اثبات تفصيل داخلي فقط وغير معتمدا خارج المحل',
    fontSize: size.smallSize,
    align: pw.TextAlign.center,
  );
  addLine(
    'لايتم اعتماد الفاتورة وتفصيلها الا بعد ايصال عربون',
    fontSize: size.smallSize,
    align: pw.TextAlign.center,
  );
  addLine(separator, align: pw.TextAlign.center);
  addLine(
    'الموظف: ${data.employeeName} -تم الطباعة بتاريخ '
    '${formatThermalDateTime(data.printedAt)}',
    fontSize: size.smallSize,
    align: pw.TextAlign.center,
  );

  final pageHeight = contentHeight + margin * 2 + 2;
  final doc = pw.Document(theme: theme);
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat(width, pageHeight),
      margin: pw.EdgeInsets.all(margin),
      build:
          (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: blocks,
          ),
    ),
  );
  return doc.save();
}

/// طباعة سند الكاشير مباشرةً على الطابعة عبر مسار الطباعة نفسه المستخدم في التطبيق.
/// Print the cashier receipt directly through the app's shared printing path.
Future<void> printCuttingBillThermalReceipt({
  required ThermalReceiptData data,
  ThermalPaperSize size = kThermalReceiptDefaultSize,
}) async {
  final bytes = await buildCuttingBillThermalReceiptPdf(data: data, size: size);
  await Printing.layoutPdf(onLayout: (_) async => bytes);
}
