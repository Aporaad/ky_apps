import 'sales_invoice_summary_model.dart';
import 'sales_parse.dart';

/// مجاميع تقرير المبيعات العلوية. / The sales report's headline totals.
class SalesReportSummary {
  final int billsCount;
  final int returnsCount;
  final double total;
  final double discount;

  /// صافي المبيعات (مجموع NET) — الإجمالي بعد الخصم.
  /// The sales net (sum of NET) — gross after discount.
  final double net;
  final double paid;
  final double remaining;

  /// إجمالي المردودات عن الفترة / the returns total over the period.
  final double returnsTotal;

  /// الصافي بعد طرح المردودات / the net after netting off returns.
  final double netAfterReturns;

  const SalesReportSummary({
    this.billsCount = 0,
    this.returnsCount = 0,
    this.total = 0,
    this.discount = 0,
    this.net = 0,
    this.paid = 0,
    this.remaining = 0,
    this.returnsTotal = 0,
    this.netAfterReturns = 0,
  });

  factory SalesReportSummary.fromJson(Map<String, dynamic> json) {
    return SalesReportSummary(
      billsCount: salesInt(json, 'bills_count') ?? 0,
      returnsCount: salesInt(json, 'returns_count') ?? 0,
      total: salesDouble(json, 'total') ?? 0,
      discount: salesDouble(json, 'discount') ?? 0,
      net: salesDouble(json, 'net') ?? 0,
      paid: salesDouble(json, 'paid') ?? 0,
      remaining: salesDouble(json, 'remaining') ?? 0,
      returnsTotal: salesDouble(json, 'returns_total') ?? 0,
      netAfterReturns: salesDouble(json, 'net_after_returns') ?? 0,
    );
  }

  static const SalesReportSummary empty = SalesReportSummary();
}

/// شريحة توزيع (حسب حالة/شهر) — عدد وقيمة.
/// A distribution slice (by status or month) — a count and an amount.
class SalesReportSlice {
  final String key;
  final int count;
  final double amount;

  const SalesReportSlice({required this.key, this.count = 0, this.amount = 0});

  factory SalesReportSlice._from(Map<String, dynamic> json, String keyField) {
    return SalesReportSlice(
      key: salesPlainText(json, keyField) ?? '',
      count: salesInt(json, 'count') ?? 0,
      amount: salesDouble(json, 'amount') ?? 0,
    );
  }

  factory SalesReportSlice.status(Map<String, dynamic> json) {
    final slice = SalesReportSlice._from(json, 'status');
    return SalesReportSlice(
      key: SalesPaymentStatus.fromKey(slice.key)?.label ?? slice.key,
      count: slice.count,
      amount: slice.amount,
    );
  }

  factory SalesReportSlice.month(Map<String, dynamic> json) =>
      SalesReportSlice._from(json, 'month');
}

/// أعلى الأصناف أو العملاء — اسم وعدد وقيمة.
/// A top item or customer — a name, a count and an amount.
class SalesReportRank {
  final String label;
  final double value;
  final int count;

  const SalesReportRank({required this.label, this.value = 0, this.count = 0});

  factory SalesReportRank.item(Map<String, dynamic> json) => SalesReportRank(
    label: salesText(json, 'sanf_name') ??
        (salesInt(json, 'sanf_no')?.toString() ?? '—'),
    value: salesDouble(json, 'amount') ?? 0,
    count: salesDouble(json, 'qty')?.toInt() ?? 0,
  );

  factory SalesReportRank.customer(Map<String, dynamic> json) => SalesReportRank(
    label: salesText(json, 'cust_name') ?? '—',
    value: salesDouble(json, 'amount') ?? 0,
    count: salesInt(json, 'count') ?? 0,
  );
}

/// صف تفصيلي واحد في جدول التقرير / one row in the report's detail table.
class SalesReportRow {
  final int billNo;
  final int year;
  final String? date;
  final String custName;
  final double? total;
  final double? discount;
  final double? net;
  final double? amountPaid;
  final double? remaining;
  final SalesPaymentStatus? paymentStatus;

  const SalesReportRow({
    required this.billNo,
    required this.year,
    this.date,
    this.custName = '',
    this.total,
    this.discount,
    this.net,
    this.amountPaid,
    this.remaining,
    this.paymentStatus,
  });

  factory SalesReportRow.fromJson(Map<String, dynamic> json) {
    return SalesReportRow(
      billNo: salesInt(json, 'bill_no') ?? 0,
      year: salesInt(json, 'year') ?? 0,
      date: salesPlainText(json, 'date'),
      custName: salesText(json, 'cust_name') ?? '',
      total: salesDouble(json, 'total'),
      discount: salesDouble(json, 'discount'),
      net: salesDouble(json, 'net'),
      amountPaid: salesDouble(json, 'amount_paid'),
      remaining: salesDouble(json, 'remaining'),
      paymentStatus: SalesPaymentStatus.fromKey(
        salesPlainText(json, 'payment_status'),
      ),
    );
  }

  String get referenceLabel => '$billNo / $year';
}

/// تقرير المبيعات الكامل: ملخّص + شرائح + تصنيفات + جدول تفصيلي.
/// The full sales report: summary + slices + rankings + a detail table.
class SalesReport {
  final SalesReportSummary summary;
  final List<SalesReportSlice> byStatus;
  final List<SalesReportSlice> byMonth;
  final List<SalesReportRank> topItems;
  final List<SalesReportRank> topCustomers;
  final List<SalesReportRow> rows;

  const SalesReport({
    this.summary = SalesReportSummary.empty,
    this.byStatus = const [],
    this.byMonth = const [],
    this.topItems = const [],
    this.topCustomers = const [],
    this.rows = const [],
  });

  factory SalesReport.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> list(String key) =>
        (json[key] as List? ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();

    return SalesReport(
      summary: SalesReportSummary.fromJson(
        Map<String, dynamic>.from(json['summary'] as Map? ?? const {}),
      ),
      byStatus: list('by_status').map(SalesReportSlice.status).toList(),
      byMonth: list('by_month').map(SalesReportSlice.month).toList(),
      topItems: list('top_items').map(SalesReportRank.item).toList(),
      topCustomers: list('top_customers').map(SalesReportRank.customer).toList(),
      rows: list('rows').map(SalesReportRow.fromJson).toList(),
    );
  }
}
