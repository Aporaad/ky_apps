import '../../../../core/utils/arabic_encoding_utils.dart';

/// Oracle's case-insensitive keys and nullable, string-encoded numbers.
dynamic financeField(Map<String, dynamic> json, String key) =>
    json[key] ?? json[key.toLowerCase()] ?? json[key.toUpperCase()];

Map<String, dynamic> financeMap(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : const <String, dynamic>{};

List<Map<String, dynamic>> financeMaps(dynamic value) =>
    value is List
        ? value.whereType<Map>().map(financeMap).toList(growable: false)
        : const [];

int? financeInt(Map<String, dynamic> json, String key) {
  final value = financeField(json, key);
  final number = value is num ? value : num.tryParse('$value'.trim());
  return number != null && number.isFinite ? number.toInt() : null;
}

double? financeDouble(Map<String, dynamic> json, String key) {
  final value = financeField(json, key);
  final number =
      value is num ? value.toDouble() : double.tryParse('$value'.trim());
  return number != null && number.isFinite ? number : null;
}

String? financeText(
  Map<String, dynamic> json,
  String key, {
  bool arabic = true,
}) {
  final value = financeField(json, key);
  if (value == null) return null;
  final text = value.toString().trim();
  if (text.isEmpty) return null;
  return arabic ? ArabicEncodingUtils.fix(text).trim() : text;
}

bool financeBool(Map<String, dynamic> json, String key) {
  final value = financeField(json, key);
  return value == true || value == 1 || value == '1' || value == 'true';
}

DateTime? financeDate(Map<String, dynamic> json, String key) {
  final value = financeText(json, key, arabic: false);
  return value == null ? null : DateTime.tryParse(value);
}

String financeIsoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

String financeDisplayDate(DateTime? date) =>
    date == null
        ? '—'
        : '${date.day.toString().padLeft(2, '0')}/'
            '${date.month.toString().padLeft(2, '0')}/${date.year}';

String financeNumber(num? value) {
  if (value == null || !value.isFinite) return '—';
  final parts = value.abs().toStringAsFixed(2).split('.');
  final whole = parts.first.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  final fraction =
      parts.length > 1 ? parts[1].replaceFirst(RegExp(r'0+$'), '') : '';
  return '${value < 0 ? '-' : ''}$whole${fraction.isEmpty ? '' : '.$fraction'}';
}

/// Both client and server round each line before summing local equivalents.
int financeCents(double value) => (value * 100).round();
double financeRound(double value) => financeCents(value) / 100;

int financeAccountCurrency(int accNo) {
  final digits = accNo.toString();
  return digits.length >= 4 ? int.tryParse(digits[3]) ?? 1 : 1;
}

class FinancePage<T> {
  final List<T> items;
  final int total;
  final int page;
  final int pages;
  final int limit;

  FinancePage({
    required List<T> items,
    required this.total,
    required this.page,
    required this.pages,
    required this.limit,
  }) : items = List.unmodifiable(items);

  bool get hasMore => page < pages;

  factory FinancePage.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) parse,
  ) {
    final meta = financeMap(financeField(json, 'meta'));
    return FinancePage(
      items: financeMaps(financeField(json, 'data')).map(parse).toList(),
      total: financeInt(meta, 'total') ?? 0,
      page: financeInt(meta, 'page') ?? 1,
      pages: financeInt(meta, 'pages') ?? 0,
      limit: financeInt(meta, 'limit') ?? 20,
    );
  }
}
