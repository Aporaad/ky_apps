import 'dart:async';
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../features/tailoring/presentation/utils/cutting_bill_thermal_receipt_pdf_builder.dart';
import '../models/thermal_printer.dart';
import '../transports/bluetooth_printer_transport.dart';
import '../transports/tcp_printer_transport.dart';
import '../transports/wifi_direct_printer_transport.dart';
import 'esc_pos_raster_builder.dart';

/// تحويل مفتاح إعداد المقاس النصي إلى [ThermalPaperSize]
/// Convert the stored paper-size setting text into [ThermalPaperSize].
ThermalPaperSize thermalPaperSizeFromValue(String? value) {
  return value?.trim() == '58'
      ? ThermalPaperSize.mm58
      : ThermalPaperSize.mm80;
}

/// منسّق الطباعة الحرارية المباشرة (ESC/POS نقطي)
/// Direct thermal printing coordinator (ESC/POS raster).
///
/// 1. يبني سند الكاشير PDF الحالي بالمقاس المختار.
/// 2. يحوّله إلى صورة نقطية بدقة 203 dpi عبر `Printing.raster`.
/// 3. يبني أمر `GS v 0` ويرسله عبر وسيط النقل (بلوتوث/شبكة/Wi-Fi Direct).
///
/// عمليات الطباعة تُسلسَل عبر قائمة انتظار ثابتة لتفادي تراكب الإرسال.
/// Print jobs are serialised through a static queue to avoid overlapping sends.
class ThermalPrintService {
  ThermalPrintService._();

  static Future<void> _queue = Future<void>.value();

  /// إضافة مهمة طباعة إلى قائمة الانتظار التسلسلية
  /// Append a print job to the serial queue.
  static Future<T> _enqueue<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _queue = _queue.then((_) async {
      try {
        completer.complete(await action());
      } catch (error, stack) {
        completer.completeError(error, stack);
      }
    });
    // لا نترك خطأً يوقف القائمة / never let one failure stall the queue.
    _queue = _queue.catchError((_) {});
    return completer.future;
  }

  /// طباعة سند الكاشير مباشرةً على الطابعة المحددة
  /// Print the cashier receipt directly on the given printer.
  static Future<void> printReceipt({
    required ThermalReceiptData data,
    required ThermalPaperSize size,
    required ThermalPrinter printer,
    double dpi = 203,
  }) {
    return _enqueue(() async {
      final pdfBytes = await buildCuttingBillThermalReceiptPdf(
        data: data,
        size: size,
      );
      await _sendPdf(
        pdfBytes: pdfBytes,
        printer: printer,
        dpi: dpi,
        size: size,
      );
    });
  }

  /// طباعة صفحة اختبار صغيرة للتحقق من الاتصال
  /// Print a small test page to verify the connection.
  static Future<void> printTestPage({
    required ThermalPrinter printer,
    required ThermalPaperSize size,
    double dpi = 203,
  }) {
    return _enqueue(() async {
      final widthMm = size.widthMm;
      final doc = pw.Document();
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat(
            widthMm * PdfPageFormat.mm,
            30 * PdfPageFormat.mm,
          ),
          margin: pw.EdgeInsets.all(3 * PdfPageFormat.mm),
          build: (_) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              pw.Text(
                'Test Print - ky_apps',
                style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 6),
              pw.Text('Printer: ${printer.name}', style: const pw.TextStyle(fontSize: 8)),
              pw.SizedBox(height: 2),
              pw.Text('${printer.transport.label} - ${printer.address}',
                  style: const pw.TextStyle(fontSize: 8)),
              pw.SizedBox(height: 2),
              pw.Text('Paper: $widthMm mm', style: const pw.TextStyle(fontSize: 8)),
            ],
          ),
        ),
      );
      final pdfBytes = await doc.save();
      await _sendPdf(
        pdfBytes: pdfBytes,
        printer: printer,
        dpi: dpi,
        size: size,
      );
    });
  }

  /// تحويل PDF إلى أمر ESC/POS وإرساله عبر وسيط النقل المناسب
  /// Convert the PDF into an ESC/POS command and send it over the right transport.
  static Future<void> _sendPdf({
    required Uint8List pdfBytes,
    required ThermalPrinter printer,
    required double dpi,
    required ThermalPaperSize size,
  }) async {
    final raster = await Printing.raster(pdfBytes, pages: [0], dpi: dpi).first;
    // عرض رأس الطباعة: 576 نقطة لورق 80مم و384 نقطة لورق 58مم. الصفحة الأعرض
    // تُقصّ على الطابعة فيتشوّه السند، فتُصغَّر هنا قبل الإرسال. لا تُكبَّر صورة
    // أصغر من عرض الرأس، فتبقى على اليسار بلا إزاحة.
    // Print head width: 576 dots for 80mm paper and 384 for 58mm. A wider page
    // is clipped by the printer and the receipt is distorted, so shrink it here.
    // A narrower image is never stretched, so it stays at the left margin.
    final headWidth = size.widthMm >= 80 ? 576 : 384;
    final width = raster.width > headWidth ? headWidth : raster.width;
    final height = raster.height;
    final pixels = scalePixelsWidth(
      width: raster.width,
      height: raster.height,
      pixels: raster.pixels,
      targetWidth: width,
    );
    final widthBytes = (width + 7) ~/ 8;
    final bitmap = bitmapFromPixels(
      width: width,
      height: height,
      pixels: pixels,
    );
    final command = buildRasterCommand(
      bitmap: bitmap,
      widthBytes: widthBytes,
      height: height,
    );

    switch (printer.transport) {
      case ThermalTransport.bluetooth:
        final granted = await BluetoothPrinterTransport.ensurePermissions();
        if (!granted) {
          throw const PrinterTransportException(
            'إذن البلوتوث مرفوض — امنح الإذن من إعدادات التطبيق',
          );
        }
        await BluetoothPrinterTransport.send(
          address: printer.address,
          data: command,
        );
        break;
      case ThermalTransport.network:
        await TcpPrinterTransport.send(
          host: printer.address,
          port: printer.port,
          data: command,
        );
        break;
      case ThermalTransport.wifiDirect:
        await WifiDirectPrinterTransport.send(
          host: printer.address,
          port: printer.port,
          data: command,
        );
        break;
    }
  }
}
