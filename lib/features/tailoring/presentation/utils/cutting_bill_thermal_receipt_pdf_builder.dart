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

/// سطر واحد في جدول سند الكاشير: مستفيد وعدد وإجمالي.
/// One line in the cashier receipt table: beneficiary, count and total.
class ThermalReceiptLine {
  final String beneficiary;
  final int qty;
  final double total;

  const ThermalReceiptLine({
    required this.beneficiary,
    required this.qty,
    required this.total,
  });
}

/// اسم المستفيد المعروض: اسمه إن وُجد، وإلا اسم العميل (طلب المستخدم).
/// The beneficiary label: their name when present, else the customer name.
String _beneficiaryLabel(String? value, String customerFallback) {
  final name = (value ?? '').trim();
  if (name.isNotEmpty) return name;
  final fallback = customerFallback.trim();
  return fallback.isEmpty ? '—' : fallback;
}

/// تجميع الأسطر في سطر واحد لكل مستفيد، مع جمع العدد والإجمالي (طلب المستخدم).
/// Group the rows into one line per beneficiary, summing the count and total.
List<ThermalReceiptLine> _groupLinesByBeneficiary(
  Iterable<({String beneficiary, int qty, double total})> rows, {
  required String customerFallback,
}) {
  final grouped = <String, ThermalReceiptLine>{};
  for (final row in rows) {
    final name = _beneficiaryLabel(row.beneficiary, customerFallback);
    final existing = grouped[name];
    grouped[name] =
        existing == null
            ? ThermalReceiptLine(
              beneficiary: name,
              qty: row.qty,
              total: row.total,
            )
            : ThermalReceiptLine(
              beneficiary: name,
              qty: existing.qty + row.qty,
              total: existing.total + row.total,
            );
  }
  return grouped.values.toList();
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
    final customerName = header.custName.trim();
    final lines = _groupLinesByBeneficiary([
      for (final model in detail.models)
        (
          beneficiary: model.beneficiary ?? '',
          qty: model.piecesCount > 0 ? model.piecesCount : model.qty,
          total: model.pieces.fold<double>(
            0,
            (sum, piece) => sum + (piece.price ?? 0),
          ),
        ),
    ], customerFallback: customerName);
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
      customerName: customerName.isEmpty ? '—' : customerName,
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
    String? employeeName,
    DateTime? printedAt,
    DateTime? billTime,
  }) {
    final name = customerName.trim();
    return ThermalReceiptData(
      companyName: letterhead.nameAr,
      companyAddress: letterhead.addressAr,
      companyPhone: letterhead.phoneNumbers,
      billNo: billNo,
      year: year,
      manualBillNo: manualBillNo,
      billKindName: cuttingBillKindName(billKind) ?? '—',
      billTime: billTime ?? DateTime.now(),
      customerName: name.isEmpty ? '—' : name,
      lines: _groupLinesByBeneficiary([
        for (final model in models)
          (
            beneficiary: model.beneficiary,
            qty: model.pieces.length,
            total: model.total,
          ),
      ], customerFallback: name),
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

/// تنسيق التاريخ والوقت بصيغة 12 ساعة مع ص/م: YYYY-MM-DD HH:MM ص/م.
/// Format date and time in 12-hour shape with ص/م: YYYY-MM-DD HH:MM ص/م.
String formatThermalDateTime(DateTime value) {
  String two(int n) => n.toString().padLeft(2, '0');
  final hour12 = value.hour % 12 == 0 ? 12 : value.hour % 12;
  final period = value.hour < 12 ? 'ص' : 'م';
  return '${value.year}-${two(value.month)}-${two(value.day)} '
      '${two(hour12)}:${two(value.minute)} $period';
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
  // عرض التفاف النص أقل قليلاً من عرض الصندوق، فلا يتجاوز أي سطر حدّه الأيمن
  // ويُقصّ طرفه. / Wrap slightly narrower than the box so no line overflows.
  final textWidth = contentWidth - 1.5;

  // كل سطر يُثبَّت على ارتفاع محسوب صريحاً داخل Stack، فلا يمكن أن يتزحزح سطر أو
  // يظهر في غير موضعه مهما اختلف حساب المحرك.
  // Every line is pinned at an explicit offset inside a Stack, so no line can shift
  // or land in the wrong place whatever the engine computes.
  final blocks = <(double, pw.Widget)>[];
  var contentHeight = 0.0;

  final gap = pw.SizedBox(height: size.bodySize * 0.6);
  final gapHeight = size.bodySize * 0.6;

  void addGap() {
    blocks.add((contentHeight, gap));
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
    final wrapped = _wrapText(text, textWidth, fs, bold: bold);
    for (final line in wrapped) {
      blocks.add((
        contentHeight,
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
      ));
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
  addLine('تاريخ الفاتورة: ${formatThermalDateTime(data.billTime)}');
  addLine('العميل: ${data.customerName}');
  addGap();

  // ── جدول المستفيدين / the beneficiaries table ──
  const headers = ['المستفيد', 'العدد', 'الإجمالي'];
  const weights = [2.6, 0.6, 1.1];
  const totalWeight = 4.3;
  final widths = [for (final w in weights) (w / totalWeight) * contentWidth];
  final padH = size == ThermalPaperSize.mm80 ? 2.0 : 1.2;
  final padV = size == ThermalPaperSize.mm80 ? 2.2 : 1.5;
  final cellSize = size.bodySize;
  final cellLineHeight = cellSize * 1.7;

  final rows = <(List<String>, bool)>[
    (headers, true),
    for (final line in data.lines)
      ([line.beneficiary, '${line.qty}', _money(line.total)], false),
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
  final tableTop = contentHeight;
  final tableRows = <pw.TableRow>[
    for (final row in rows) buildRow(row.$1, row.$2),
  ];
  blocks.add((
    tableTop,
    pw.Table(
      border: pw.TableBorder.all(color: PdfColors.black, width: 0.4),
      columnWidths: {
        for (var i = 0; i < reversedWidths.length; i++)
          i: pw.FixedColumnWidth(reversedWidths[i]),
      },
      children: tableRows,
    ),
  ));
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
  // سطرا الختام يبقى كل منهما في آخر الورقة، والوقت بصيغة 12 ساعة (طلب المستخدم).
  // The two closing lines stay at the end of the paper, the time in 12-hour shape.
  addLine(
    'الموظف: ${data.employeeName} , تاريخ الطباعة: ${formatThermalDateTime(data.printedAt)}',
    fontSize: size.smallSize,
    align: pw.TextAlign.center,
  );
  addLine(' ', fontSize: size.smallSize, align: pw.TextAlign.center);
  addLine('- ', fontSize: size.smallSize, align: pw.TextAlign.center);

  final pageHeight = contentHeight + margin * 2 + 4;
  final doc = pw.Document(theme: theme);
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat(width, pageHeight),
      margin: pw.EdgeInsets.all(margin),
      build:
          (context) => pw.Stack(
            children: [
              for (final block in blocks)
                pw.Positioned(
                  top: block.$1,
                  left: 0,
                  right: 0,
                  child: block.$2,
                ),
            ],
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
