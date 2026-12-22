import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import '../services/esc_pos_raster_builder.dart';

/// إرسال بايتات ESC/POS عبر TCP للمنفذ 9100 — للطابعات الشبكية وWi-Fi Direct
/// Send ESC/POS bytes over TCP port 9100 — network and Wi-Fi Direct printers.
class TcpPrinterTransport {
  /// إرسال البيانات مقسّمة إلى شرائح مع مهلة اتصال
  /// Send the data in chunks with a connection timeout.
  static Future<void> send({
    required String host,
    int port = 9100,
    required Uint8List data,
    Duration timeout = const Duration(seconds: 5),
    int chunkSize = 4096,
  }) async {
    final address = host.trim();
    if (address.isEmpty) {
      throw const PrinterTransportException('عنوان الطابعة فارغ');
    }
    if (data.isEmpty) return;

    Socket? socket;
    try {
      socket = await Socket.connect(address, port, timeout: timeout);
      for (final chunk in chunkBytes(data, chunkSize: chunkSize)) {
        socket.add(chunk);
        await socket.flush();
        // مهلة صغيرة بين الشرائح تمنع إغراق مخزن الطابعة
        // A short pause between chunks keeps the printer buffer from overflowing.
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
      await socket.flush();
    } on SocketException catch (e) {
      throw PrinterTransportException(
        'تعذّر الاتصال بالطابعة $address:$port (${e.message})',
      );
    } on TimeoutException {
      throw PrinterTransportException(
        'انتهت مهلة الاتصال بالطابعة $address:$port',
      );
    } finally {
      try {
        await socket?.close();
      } catch (_) {
        // إغلاق المتجر فشل — نعيد الخطأ الأصلي إن وُجد
        // Closing failed — rethrow the original error if any.
      }
    }
  }
}

/// استثناء نقل الطابعة برسالة عربية واضحة
/// A printer-transport exception with a clear Arabic message.
class PrinterTransportException implements Exception {
  final String message;

  const PrinterTransportException(this.message);

  @override
  String toString() => message;
}
