import '../../../../core/utils/arabic_encoding_utils.dart';

/// مساعدات قراءة حقول المبيعات — مشتركة بين نماذج الميزة كلها
/// Sales field readers — shared by every model of the feature.
///
/// مصدر البيانات أوراكل: المفاتيح قد تصل بأي حالة، والأرقام نصوصاً، والعربية بايتات
/// CP1256 مشوّهة (يُصلحها الخادم أصلاً، لكن الحارس هنا بلا ضرر). التطبيع كله هنا لا في الواجهة.
/// The source is Oracle: keys may arrive in either case and numbers as strings. All normalisation
/// lives here, not in the UI.

/// قيمة حقل من خريطة JSON بحثاً عن الحالتين (كبرى/صغرى)
/// A field value looked up in both key cases (upper/lower).
dynamic salesField(Map<String, dynamic> json, String key) {
  if (json.containsKey(key)) return json[key];
  final lower = key.toLowerCase();
  if (json.containsKey(lower)) return json[lower];
  final upper = key.toUpperCase();
  if (json.containsKey(upper)) return json[upper];
  return null;
}

/// رقم صحيح مع دعم النص والأرقام العشرية / an integer supporting strings and decimals.
int? salesInt(Map<String, dynamic> json, String key) {
  final v = salesField(json, key);
  if (v == null) return null;
  if (v is int) return v;
  if (v is double) return v.toInt();
  return int.tryParse(v.toString().trim());
}

/// رقم عشري مع دعم النص والعرب / a decimal supporting strings and ints.
double? salesDouble(Map<String, dynamic> json, String key) {
  final v = salesField(json, key);
  if (v == null) return null;
  if (v is double) return v;
  if (v is int) return v.toDouble();
  final s = v.toString().trim();
  if (s.isEmpty) return null;
  return double.tryParse(s);
}

/// نص بعد إصلاح الترميز — الفارغ يصبح `null` / text with encoding repaired; blank becomes null.
String? salesText(Map<String, dynamic> json, String key) {
  final v = salesField(json, key);
  if (v == null) return null;
  final s = v.toString().trim();
  if (s.isEmpty) return null;
  final fixed = ArabicEncodingUtils.fix(s).trim();
  return fixed.isEmpty ? null : fixed;
}

/// نص غير عربي (هواتف، أكواد) بلا تصحيح ترميز / a non-Arabic text with no encoding repair.
String? salesPlainText(Map<String, dynamic> json, String key) {
  final v = salesField(json, key);
  if (v == null) return null;
  final s = v.toString().trim();
  return s.isEmpty ? null : s;
}

/// تاريخ من نص ISO قد يحمل وقتاً أو لاحقة `Z` / an ISO date that may carry a time or `Z`.
DateTime? salesDate(Map<String, dynamic> json, String key) {
  final s = salesPlainText(json, key);
  if (s == null) return null;
  return DateTime.tryParse(s);
}

/// تنسيق رقم للعرض: بلا كسور زائدة وبفاصلة الآلاف / format a number for display.
String salesNumber(double? value, {int decimals = 2}) {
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

/// ضمّ نصين غير فارغين بفاصل / join non-empty texts with a separator, dropping blanks.
String salesJoin(List<String?> parts, {String separator = ' · '}) {
  final kept = parts.whereType<String>().where((p) => p.trim().isNotEmpty);
  return kept.join(separator);
}

/// التاريخ بصيغة يوم/شهر/سنة للعرض / format a date as DD/MM/YYYY for display.
String salesFormatDate(DateTime? d) {
  if (d == null) return '—';
  return '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}/${d.year}';
}
