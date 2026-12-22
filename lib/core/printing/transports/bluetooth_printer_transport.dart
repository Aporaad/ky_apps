import 'package:flutter/services.dart';

import 'tcp_printer_transport.dart' show PrinterTransportException;

/// وسيط طباعة البلوتوث (SPP/RFCOMM) فوق القناة الأصلية `ky_apps/thermal_printer`
/// Bluetooth print transport (SPP/RFCOMM) over the `ky_apps/thermal_printer` native channel.
///
/// القناة الأصلية في `android/app/src/main/kotlin/com/alkaboudy/app/MainActivity.kt`
/// تستخدم UUID القياسي `00001101-0000-1000-8000-00805F9B34FB`.
/// The native channel uses the standard SPP UUID.
class BluetoothPrinterTransport {
  static const MethodChannel _channel = MethodChannel('ky_apps/thermal_printer');

  /// طلب أذونات البلوتوث وقت التشغيل (Android 12+)
  /// Request Bluetooth runtime permissions (Android 12+).
  static Future<bool> ensurePermissions() async {
    try {
      final granted = await _channel.invokeMethod<bool>('ensureBluetoothPermissions');
      return granted ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (e) {
      throw PrinterTransportException(
        e.message ?? 'تعذّر الحصول على إذن البلوتوث',
      );
    }
  }

  /// قائمة أجهزة البلوتوث المقترنة: `[{name, address, isPrinter}]`
  /// List of bonded Bluetooth devices: `[{name, address, isPrinter}]`.
  /// `isPrinter` تعني أن جهاز الجهة الأخرى من فئة الطباعة/التصوير.
  /// `isPrinter` means the remote device has the imaging/printer major class.
  static Future<List<({String name, String address, bool isPrinter})>>
      pairedDevices() async {
    try {
      final raw = await _channel.invokeListMethod<dynamic>('bluetoothPairedDevices');
      final out = <({String name, String address, bool isPrinter})>[];
      for (final item in raw ?? const []) {
        if (item is Map) {
          final address = (item['address'] ?? '').toString().trim();
          final name = (item['name'] ?? '').toString().trim();
          final printer = item['isPrinter'] == true || item['isPrinter'] == 'true';
          if (address.isNotEmpty) {
            out.add((
              name: name.isEmpty ? address : name,
              address: address,
              isPrinter: printer,
            ));
          }
        }
      }
      return out;
    } on MissingPluginException {
      return const [];
    } on PlatformException catch (e) {
      throw PrinterTransportException(
        e.message ?? 'تعذّر قراءة أجهزة البلوتوث المقترنة',
      );
    }
  }

  /// إرسال بايتات ESC/POS إلى طابعة بلوتوث SPP
  /// Send ESC/POS bytes to a Bluetooth SPP printer.
  static Future<void> send({
    required String address,
    required Uint8List data,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final mac = address.trim();
    if (mac.isEmpty) {
      throw const PrinterTransportException('عنوان البلوتوث فارغ');
    }
    if (data.isEmpty) return;

    try {
      await _channel.invokeMethod<void>('bluetoothPrint', {
        'address': mac,
        'bytes': data,
        'timeoutMs': timeout.inMilliseconds,
      });
    } on MissingPluginException {
      throw const PrinterTransportException(
        'طباعة البلوتوث غير متاحة على هذا النظام',
      );
    } on PlatformException catch (e) {
      throw PrinterTransportException(
        e.message ?? 'تعذّر الاتصال بطابعة البلوتوث',
      );
    }
  }
}
