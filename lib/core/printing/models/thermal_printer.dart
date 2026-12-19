/// نوع اتصال الطابعة الحرارية
/// The thermal printer transport kind.
enum ThermalTransport {
  bluetooth('bluetooth', 'بلوتوث'),
  network('network', 'شبكة (Wi-Fi/LAN)'),
  wifiDirect('wifiDirect', 'Wi-Fi Direct');

  const ThermalTransport(this.key, this.label);

  /// المفتاح المخزَّن في JSON / the stored JSON key.
  final String key;

  /// التسمية العربية للعرض / the Arabic display label.
  final String label;

  static ThermalTransport fromKey(Object? value) {
    final text = value?.toString().trim();
    for (final item in ThermalTransport.values) {
      if (item.key == text) return item;
    }
    return ThermalTransport.network;
  }
}

/// سجل طابعة حرارية — يُخزَّن محلياً على الجهاز (ولا يُرفع للقاعدة)
/// A thermal printer record — stored locally on the device (never uploaded).
///
/// المقاس ليس جزءاً من السجل: مصدره الوحيد إعداد `thermal_paper_size` في القاعدة.
/// The paper size is not part of the record: its single source is `thermal_paper_size`.
class ThermalPrinter {
  final String id;
  final String name;
  final ThermalTransport transport;

  /// MAC للبلوتوث / IP للشبكة أو Wi-Fi Direct
  /// Bluetooth MAC / IP for network or Wi-Fi Direct.
  final String address;

  /// المنفذ — للشبكة وWi-Fi Direct فقط (الافتراضي 9100)
  /// Port — network and Wi-Fi Direct only (default 9100).
  final int port;

  const ThermalPrinter({
    required this.id,
    required this.name,
    required this.transport,
    required this.address,
    this.port = 9100,
  });

  factory ThermalPrinter.fromJson(Map<String, dynamic> json) {
    final transport = ThermalTransport.fromKey(json['transport']);
    final address = (json['address'] ?? '').toString().trim();
    final portRaw = json['port'];
    final port = portRaw is num
        ? portRaw.toInt()
        : int.tryParse(portRaw?.toString() ?? '') ?? 9100;
    final id = (json['id'] ?? '').toString().trim();
    final name = (json['name'] ?? '').toString().trim();

    return ThermalPrinter(
      id: id.isNotEmpty ? id : '${transport.key}-$address',
      name: name.isNotEmpty ? name : address,
      transport: transport,
      address: address,
      port: port > 0 ? port : 9100,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'transport': transport.key,
    'address': address,
    'port': port,
  };

  /// وصف مختصر للعرض: النوع + العنوان
  /// Short display summary: transport plus address.
  String get summary {
    final suffix = transport == ThermalTransport.bluetooth
        ? address
        : '$address:$port';
    return '${transport.label} — $suffix';
  }

  @override
  bool operator ==(Object other) {
    return other is ThermalPrinter && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
