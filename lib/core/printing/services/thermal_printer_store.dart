import 'dart:convert';

import '../../storage/secure_storage_service.dart';
import '../models/thermal_printer.dart';

/// مخزن الطابعات الحرارية المحلي (طابعة افتراضية + قائمة معروفة)
/// Local thermal-printer store (default printer plus known list).
///
/// يقرأ/يكتب فوق `SecureStorageService`. المفاتيح تبقى بعد تسجيل الخروج ولا تُمحى
/// إلا بـ `purgeEverything()`.
/// Reads/writes over `SecureStorageService`. The keys survive logout and are
/// removed only by `purgeEverything()`.
class ThermalPrinterStore {
  ThermalPrinterStore(this._storage);

  final SecureStorageService _storage;

  /// الطابعة الافتراضية المحفوظة (null = لا طابعة)
  /// The saved default printer (null means none).
  Future<ThermalPrinter?> getDefaultPrinter() async {
    final raw = await _storage.getDefaultThermalPrinter();
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final printer = ThermalPrinter.fromJson(decoded);
        if (printer.address.isNotEmpty) return printer;
      }
    } catch (_) {
      // بيانات تالفة = لا طابعة، لا انهيار
      // Corrupt data means no printer, never a crash.
    }
    return null;
  }

  Future<void> saveDefaultPrinter(ThermalPrinter printer) async {
    await _storage.saveDefaultThermalPrinter(jsonEncode(printer.toJson()));
  }

  Future<void> deleteDefaultPrinter() => _storage.deleteDefaultThermalPrinter();

  /// قائمة الطابعات المعروفة المحفوظة (شبكة/Wi-Fi Direct اليدوية + البلوتوث)
  /// The saved known printers list (manual network/Wi-Fi Direct + Bluetooth).
  Future<List<ThermalPrinter>> getKnownPrinters() async {
    final raw = await _storage.getThermalPrinters();
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((item) => ThermalPrinter.fromJson(
                  item.map((k, v) => MapEntry(k.toString(), v)),
                ))
            .where((printer) => printer.address.isNotEmpty)
            .toList(growable: false);
      }
    } catch (_) {
      // تجاهل التالف / ignore corrupt data.
    }
    return const [];
  }

  /// حفظ طابعة معروفة (إضافة أو استبدال بنفس المعرّف)
  /// Persist a known printer (add or replace by id).
  Future<List<ThermalPrinter>> saveKnownPrinter(ThermalPrinter printer) async {
    final current = [...await getKnownPrinters()];
    final index = current.indexWhere((item) => item.id == printer.id);
    if (index >= 0) {
      current[index] = printer;
    } else {
      current.add(printer);
    }
    await _storage.saveThermalPrinters(
      jsonEncode(current.map((item) => item.toJson()).toList()),
    );
    return current;
  }

  /// حذف طابعة معروفة (وإن كانت هي الافتراضية يُحذف الاختيار الافتراضي أيضاً)
  /// Remove a known printer (also clears the default selection when it matches).
  Future<List<ThermalPrinter>> removeKnownPrinter(String id) async {
    final current = (await getKnownPrinters())
        .where((item) => item.id != id)
        .toList(growable: false);
    await _storage.saveThermalPrinters(
      jsonEncode(current.map((item) => item.toJson()).toList()),
    );
    final defaultPrinter = await getDefaultPrinter();
    if (defaultPrinter?.id == id) {
      await deleteDefaultPrinter();
    }
    return current;
  }
}
