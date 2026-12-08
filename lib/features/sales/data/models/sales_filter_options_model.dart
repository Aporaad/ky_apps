import 'sales_parse.dart';

/// عنصر مرجعي للفلترة (نوع مبيعات / مجموعة رئيسية / مجموعة فرعية / فئة).
/// A filter reference option (bill type / main group / sub group / category).
class SalesFilterOptionItem {
  final int id;
  final String name;
  final int? groupNo;

  const SalesFilterOptionItem({
    required this.id,
    required this.name,
    this.groupNo,
  });

  factory SalesFilterOptionItem.fromJson(Map<String, dynamic> json) {
    return SalesFilterOptionItem(
      id: salesInt(json, 'id') ?? 0,
      name: salesText(json, 'name') ?? '',
      groupNo: salesInt(json, 'group_no'),
    );
  }
}

/// خيارات فلترة قائمة المبيعات (facets) كما يجمعها الخادم من القاعدة.
/// The sales-list filter options (facets) as the server aggregates them.
///
/// أنواع الفواتير أكواد رقمية بلا قاموس أسماء في القاعدة؛ والفروع والسنوات أرقام؛ ووسائل
/// السداد نصوص حرة كما خزّنها النظام القديم. القوائم المنسدلة تُملأ من هنا لا من تخمين العميل.
/// Bill types are numeric codes with no name dictionary; years/branches are numbers; payment
/// methods are free text as the legacy system stored them.
class SalesFilterOptions {
  final List<int> years;
  final List<int> branches;
  final List<int> billTypes;
  final List<SalesFilterOptionItem> billTypeOptions;
  final List<SalesFilterOptionItem> mainGroups;
  final List<SalesFilterOptionItem> subGroups;
  final List<SalesFilterOptionItem> categories;

  /// وسائل السداد المميزة (PAYMENT_METHOD) — فارغة في المردودات.
  /// The distinct payment methods (PAYMENT_METHOD) — empty for returns.
  final List<String> paymentMethods;

  const SalesFilterOptions({
    this.years = const [],
    this.branches = const [],
    this.billTypes = const [],
    this.billTypeOptions = const [],
    this.mainGroups = const [],
    this.subGroups = const [],
    this.categories = const [],
    this.paymentMethods = const [],
  });

  static const SalesFilterOptions empty = SalesFilterOptions();

  factory SalesFilterOptions.fromJson(Map<String, dynamic> json) {
    final billTypes = _ints(salesField(json, 'bill_types'));
    final parsedBillTypeOptions = _items(salesField(json, 'bill_type_options'));

    return SalesFilterOptions(
      years: _ints(salesField(json, 'years')),
      branches: _ints(salesField(json, 'branches')),
      billTypes: billTypes,
      billTypeOptions:
          parsedBillTypeOptions.isNotEmpty
              ? parsedBillTypeOptions
              : [
                for (final bt in billTypes)
                  SalesFilterOptionItem(
                    id: bt,
                    name: switch (bt) {
                      1 => 'نقدي',
                      2 => 'آجل',
                      3 => 'متعدد',
                      _ => 'نوع $bt',
                    },
                  ),
              ],
      mainGroups: _items(salesField(json, 'main_groups')),
      subGroups: _items(salesField(json, 'sub_groups')),
      categories: _items(salesField(json, 'categories')),
      paymentMethods: _strings(salesField(json, 'payment_methods')),
    );
  }

  static List<SalesFilterOptionItem> _items(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map(
          (e) => SalesFilterOptionItem.fromJson(Map<String, dynamic>.from(e)),
        )
        .where((item) => item.id != 0 || item.name.isNotEmpty)
        .toList();
  }

  static List<int> _ints(dynamic raw) {
    if (raw is! List) return const [];
    final result = <int>[];
    for (final value in raw) {
      final parsed =
          value is int
              ? value
              : value is double
              ? value.toInt()
              : int.tryParse(value.toString().trim());
      if (parsed != null) result.add(parsed);
    }
    return result;
  }

  static List<String> _strings(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .map((e) => e?.toString().trim() ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
  }
}

/// حالة السداد في الفلتر — المفتاح هو مفتاح الخادم نفسه.
/// The payment-status filter — the value is the server key itself.
enum SalesPaymentFilter {
  paid('paid', 'مدفوعة'),
  partial('partial', 'جزئية'),
  unpaid('unpaid', 'غير مدفوعة');

  const SalesPaymentFilter(this.key, this.label);

  final String key;
  final String label;

  static SalesPaymentFilter? fromKey(String? key) => switch (key) {
    'paid' => SalesPaymentFilter.paid,
    'partial' => SalesPaymentFilter.partial,
    'unpaid' => SalesPaymentFilter.unpaid,
    _ => null,
  };
}

/// حقل فرز قائمة الفواتير — المفاتيح هي القائمة البيضاء على الخادم حرفياً.
/// The invoice-list sort field — keys are literally the server's whitelist.
enum SalesInvoiceSortField {
  date('date', 'التاريخ'),
  billNo('bill_no', 'رقم الفاتورة'),
  manualNo('manual_no', 'الرقم اليدوي'),
  customer('customer', 'اسم العميل'),
  total('total', 'الإجمالي'),
  net('net', 'الصافي');

  const SalesInvoiceSortField(this.key, this.label);

  final String key;
  final String label;

  static SalesInvoiceSortField fromKey(String? key) =>
      SalesInvoiceSortField.values.firstWhere(
        (f) => f.key == key,
        orElse: () => SalesInvoiceSortField.date,
      );
}

/// حقل فرز قائمة المردودات — مفاتيح الخادم نفسها.
/// The returns-list sort field — the server keys.
enum SalesReturnSortField {
  date('date', 'التاريخ'),
  returnNo('return_no', 'رقم المردود'),
  manualNo('manual_no', 'الرقم اليدوي'),
  customer('customer', 'اسم العميل'),
  net('net', 'الصافي'),
  total('total', 'الإجمالي');

  const SalesReturnSortField(this.key, this.label);

  final String key;
  final String label;

  static SalesReturnSortField fromKey(String? key) => SalesReturnSortField
      .values
      .firstWhere((f) => f.key == key, orElse: () => SalesReturnSortField.date);
}
