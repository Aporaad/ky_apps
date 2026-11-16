import 'sales_parse.dart';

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

  /// وسائل السداد المميزة (PAYMENT_METHOD) — فارغة في المردودات.
  /// The distinct payment methods (PAYMENT_METHOD) — empty for returns.
  final List<String> paymentMethods;

  const SalesFilterOptions({
    this.years = const [],
    this.branches = const [],
    this.billTypes = const [],
    this.paymentMethods = const [],
  });

  static const SalesFilterOptions empty = SalesFilterOptions();

  factory SalesFilterOptions.fromJson(Map<String, dynamic> json) {
    return SalesFilterOptions(
      years: _ints(salesField(json, 'years')),
      branches: _ints(salesField(json, 'branches')),
      billTypes: _ints(salesField(json, 'bill_types')),
      paymentMethods: _strings(salesField(json, 'payment_methods')),
    );
  }

  static List<int> _ints(dynamic raw) {
    if (raw is! List) return const [];
    final result = <int>[];
    for (final value in raw) {
      final parsed = value is int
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

  static SalesReturnSortField fromKey(String? key) =>
      SalesReturnSortField.values.firstWhere(
        (f) => f.key == key,
        orElse: () => SalesReturnSortField.date,
      );
}
