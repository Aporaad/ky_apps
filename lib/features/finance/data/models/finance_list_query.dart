import 'finance_parse.dart';

enum FinanceSortField {
  date('التاريخ'),
  no('الرقم'),
  amount('المبلغ'),
  name('الاسم');

  final String label;
  const FinanceSortField(this.label);
}

/// Shared filter criteria; screens only expose fields supported by their endpoint.
class FinanceFilters {
  /// الفلتر الافتراضي لقائمتي القيود (العامة والمؤقتة): القيود اليدوية فقط
  /// Default filter for both entry lists: manual entries only.
  static const FinanceFilters manualEntries = FinanceFilters(editable: true);

  /// الفلتر الافتراضي لسندات القبض: غير المرتبطة بفاتورة فقط
  /// Default filter for receipt vouchers: the ones not tied to an invoice.
  static const FinanceFilters unlinkedVouchers = FinanceFilters(linked: false);

  final DateTime? fromDate;
  final DateTime? toDate;
  final Set<int> types;
  final String? source;
  final int? accNo;
  final int? custNo;
  final int? curNo;
  final int? year;
  final double? minAmount;
  final double? maxAmount;
  final bool mine;
  final bool editable;
  final bool periodic;
  final bool? linked;

  const FinanceFilters({
    this.fromDate,
    this.toDate,
    this.types = const {},
    this.source,
    this.accNo,
    this.custNo,
    this.curNo,
    this.year,
    this.minAmount,
    this.maxAmount,
    this.mine = false,
    this.editable = false,
    this.periodic = false,
    this.linked,
  });

  /// هل خرج المستخدم عن فلتر أساسي محدد؟ — تمييز الفلتر الفعلي عن الافتراضي
  /// True when the user moved away from a given baseline. Lists show their default filters
  /// silently, so the toolbar indicator only lights up on a real, deliberate change.
  bool differsFrom(FinanceFilters baseline) {
    final mine = toQuery();
    final theirs = baseline.toQuery();
    if (mine.length != theirs.length) return true;
    for (final entry in mine.entries) {
      if (!_sameValue(entry.value, theirs[entry.key])) return true;
    }

    return false;
  }

  bool get isActive => toQuery().isNotEmpty;
  String? get validationError {
    // Validate the calendar dates sent to Oracle, without hidden time-of-day.
    if (fromDate != null &&
        toDate != null &&
        financeIsoDate(fromDate!).compareTo(financeIsoDate(toDate!)) > 0) {
      return 'بداية الفترة تتجاوز نهايتها';
    }
    if (minAmount != null && (!minAmount!.isFinite || minAmount! < 0) ||
        maxAmount != null && (!maxAmount!.isFinite || maxAmount! < 0)) {
      return 'أدخل مبلغاً صالحاً';
    }
    if (minAmount != null && maxAmount != null && minAmount! > maxAmount!) {
      return 'الحد الأدنى يتجاوز الحد الأعلى';
    }
    return null;
  }

  Map<String, dynamic> toQuery() => {
    if (fromDate != null) 'from_date': financeIsoDate(fromDate!),
    if (toDate != null) 'to_date': financeIsoDate(toDate!),
    if (types.isNotEmpty) 'types[]': types.toList()..sort(),
    if (source != null && source!.isNotEmpty) 'source': source,
    if (accNo != null) 'acc_no': accNo,
    if (custNo != null) 'cust_no': custNo,
    if (curNo != null) 'cur_no': curNo,
    if (year != null) 'year': year,
    if (minAmount != null) 'min_amount': minAmount,
    if (maxAmount != null) 'max_amount': maxAmount,
    if (mine) 'mine': 1,
    if (editable) 'editable': 1,
    if (periodic) 'periodic': 1,
    if (linked != null) 'linked': linked! ? 1 : 0,
  };
}

/// مقارنة قيمتين من استعلام الفلترة؛ `types[]` قائمة أرقام بينما الباقي قيم مفردة
/// Compares two filter values: `types[]` is a list of numbers, everything else is scalar.
bool _sameValue(Object? value, Object? other) {
  if (value is List && other is List) {
    if (value.length != other.length) return false;
    for (var i = 0; i < value.length; i++) {
      if (value[i] != other[i]) return false;
    }

    return true;
  }

  return value == other;
}

class FinanceListQuery {
  final String search;
  final FinanceFilters filters;
  final FinanceSortField sort;
  final bool descending;
  const FinanceListQuery({
    this.search = '',
    this.filters = const FinanceFilters(),
    this.sort = FinanceSortField.date,
    this.descending = true,
  });

  FinanceListQuery copyWith({
    String? search,
    FinanceFilters? filters,
    FinanceSortField? sort,
    bool? descending,
  }) => FinanceListQuery(
    search: search ?? this.search,
    filters: filters ?? this.filters,
    sort: sort ?? this.sort,
    descending: descending ?? this.descending,
  );

  Map<String, dynamic> toQuery({int page = 1, int limit = 20}) => {
    if (search.trim().isNotEmpty) 'search': search.trim(),
    ...filters.toQuery(),
    'sort': sort.name,
    'dir': descending ? 'desc' : 'asc',
    'page': page,
    'limit': limit,
  };
}
