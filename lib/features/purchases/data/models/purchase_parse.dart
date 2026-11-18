import '../../../../core/utils/arabic_encoding_utils.dart';

/// مساعدات قراءة حقول المشتريات — مشتركة بين نماذج الميزة كلها
/// Purchases field readers — shared by every model of the feature.
///
/// المصدر أوراكل: المفاتيح قد تصل بأي حالة، والأرقام نصوصاً، والعربية بايتات CP1256 مشوّهة
/// (يُصلحها الخادم أصلاً، والحارس هنا بلا ضرر). التطبيع كله هنا لا في الواجهة.
/// The source is Oracle: keys may arrive in either case and numbers as strings. All normalisation
/// lives here, not in the UI.
dynamic purchaseField(Map<String, dynamic> json, String key) {
  if (json.containsKey(key)) return json[key];
  final lower = key.toLowerCase();
  if (json.containsKey(lower)) return json[lower];
  final upper = key.toUpperCase();
  if (json.containsKey(upper)) return json[upper];
  return null;
}

/// رقم صحيح مع دعم النص والأرقام العشرية / an integer supporting strings and decimals.
int? purchaseInt(Map<String, dynamic> json, String key) {
  final v = purchaseField(json, key);
  if (v == null) return null;
  if (v is int) return v;
  if (v is double) return v.toInt();
  return int.tryParse(v.toString().trim());
}

/// رقم عشري مع دعم النص والعرب / a decimal supporting strings and ints.
double? purchaseDouble(Map<String, dynamic> json, String key) {
  final v = purchaseField(json, key);
  if (v == null) return null;
  if (v is double) return v;
  if (v is int) return v.toDouble();
  final s = v.toString().trim();
  if (s.isEmpty) return null;
  return double.tryParse(s);
}

/// نص بعد إصلاح الترميز — الفارغ يصبح `null` / text with encoding repaired; blank becomes null.
String? purchaseText(Map<String, dynamic> json, String key) {
  final v = purchaseField(json, key);
  if (v == null) return null;
  final s = v.toString().trim();
  if (s.isEmpty) return null;
  final fixed = ArabicEncodingUtils.fix(s).trim();
  return fixed.isEmpty ? null : fixed;
}

/// نص غير عربي (هواتف، أكواد) بلا تصحيح ترميز / a non-Arabic text with no encoding repair.
String? purchasePlainText(Map<String, dynamic> json, String key) {
  final v = purchaseField(json, key);
  if (v == null) return null;
  final s = v.toString().trim();
  return s.isEmpty ? null : s;
}

/// تاريخ من نص ISO / a date from an ISO string.
DateTime? purchaseDate(Map<String, dynamic> json, String key) {
  final s = purchasePlainText(json, key);
  if (s == null) return null;
  return DateTime.tryParse(s);
}

/// تنسيق رقم للعرض: بلا كسور زائدة وبفاصلة الآلاف / format a number for display.
String purchaseNumber(double? value, {int decimals = 2}) {
  if (value == null) return '';
  final isWhole = value == value.truncateToDouble();
  final fixed = value.abs().toStringAsFixed(isWhole ? 0 : decimals);
  final parts = fixed.split('.');
  final digits = parts[0];
  final buffer = StringBuffer();

  for (var i = 0; i < digits.length; i++) {
    final fromEnd = digits.length - i;
    if (i > 0 && fromEnd % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }

  final joined = parts.length > 1 ? '$buffer.${parts[1]}' : buffer.toString();
  return value < 0 ? '-$joined' : joined;
}

/// التاريخ بصيغة يوم/شهر/سنة للعرض / format a date as DD/MM/YYYY for display.
String purchaseFormatDate(DateTime? d) {
  if (d == null) return '—';
  return '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}/${d.year}';
}

/// تاريخ للإرسال إلى الخادم / a date for the server.
String purchaseIsoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// ضمّ نصوص غير فارغة / join non-empty texts.
String purchaseJoin(List<String?> parts, {String separator = ' · '}) {
  final kept = parts.whereType<String>().where((p) => p.trim().isNotEmpty);
  return kept.join(separator);
}

/// قراءة قائمة كائنات مع حماية من الشكل غير المتوقع
/// Read a list of maps, tolerating an unexpected shape.
List<Map<String, dynamic>> purchaseList(dynamic value) {
  if (value is! List) return const [];
  return value.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
}
