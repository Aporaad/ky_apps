import 'package:flutter/services.dart';

import 'tcp_printer_transport.dart';

/// استثناءات القناة الأصلية تُعاد بصيغة `PrinterTransportException`
/// Native channel errors are rethrown as `PrinterTransportException`.
PrinterTransportException _platformError(Object error, String fallback) {
  if (error is PrinterTransportException) return error;
  if (error is PlatformException) {
    return PrinterTransportException(error.message ?? fallback);
  }
  if (error is MissingPluginException) {
    return const PrinterTransportException('Wi-Fi Direct غير متاح على هذا النظام');
  }
  return PrinterTransportException(fallback);
}

/// وسيط Wi-Fi Direct — الكشف عبر القناة الأصلية ثم الإرسال عبر TCP 9100
/// Wi-Fi Direct transport — discovery over the native channel, then TCP 9100 send.
///
/// الطابعات التي تبث شبكتها الخاصة تُدخل بعنوان IP يدوياً (مثل 192.168.4.1)
/// وتُرسل عبر نفس طبقة TCP.
/// Printers broadcasting their own network are added by manual IP and sent
/// through the same TCP layer.
class WifiDirectPrinterTransport {
  static const MethodChannel _channel = MethodChannel('ky_apps/thermal_printer');

  /// طلب أذونات Wi-Fi Direct (Android 13+ NEARBY_WIFI_DEVICES)
  /// Request Wi-Fi Direct runtime permissions (Android 13+ NEARBY_WIFI_DEVICES).
  static Future<bool> ensurePermissions() async {
    try {
      final granted =
          await _channel.invokeMethod<bool>('ensureWifiDirectPermissions');
      return granted ?? false;
    } on MissingPluginException {
      return false;
    } catch (e) {
      throw _platformError(e, 'تعذّر الحصول على إذن Wi-Fi Direct');
    }
  }

  /// كشف أجهزة Wi-Fi Direct القريبة: `[{name, address, ip}]`
  /// Discover nearby Wi-Fi Direct devices: `[{name, address, ip}]`.
  static Future<List<({String name, String address, String ip})>>
      discoverDevices() async {
    try {
      final raw =
          await _channel.invokeListMethod<dynamic>('wifiDirectDiscover');
      final out = <({String name, String address, String ip})>[];
      for (final item in raw ?? const []) {
        if (item is Map) {
          final address = (item['address'] ?? '').toString().trim();
          final name = (item['name'] ?? '').toString().trim();
          final ip = (item['ip'] ?? '').toString().trim();
          if (address.isNotEmpty || ip.isNotEmpty) {
            out.add((
              name: name.isEmpty ? (ip.isEmpty ? address : ip) : name,
              address: address,
              ip: ip,
            ));
          }
        }
      }
      return out;
    } on MissingPluginException {
      return const [];
    } catch (e) {
      throw _platformError(e, 'تعذّر كشف أجهزة Wi-Fi Direct');
    }
  }

  /// إرسال بايتات عبر TCP إلى مضيف Wi-Fi Direct
  /// Send bytes over TCP to a Wi-Fi Direct host.
  static Future<void> send({
    required String host,
    int port = 9100,
    required Uint8List data,
    Duration timeout = const Duration(seconds: 5),
  }) {
    return TcpPrinterTransport.send(
      host: host,
      port: port,
      data: data,
      timeout: timeout,
    );
  }
}
