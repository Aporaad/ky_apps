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

/// شريحة توزيع (حسب حالة/فئة/فترة) — عدد وقيمة.
/// A distribution slice (by status, category or period) — a count and an amount.
class SalesReportSlice {
  final String key;
  final int count;
  final double amount;

  const SalesReportSlice({required this.key, this.count = 0, this.amount = 0});

  factory SalesReportSlice._from(
    Map<String, dynamic> json,
    String keyField, {
    bool isArabic = false,
  }) {
    return SalesReportSlice(
      key:
          (isArabic
              ? salesText(json, keyField)
              : salesPlainText(json, keyField)) ??
          '',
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

  factory SalesReportSlice.billType(Map<String, dynamic> json) {
    final bt = salesInt(json, 'bill_type');
    final label =
        salesText(json, 'label') ??
        switch (bt) {
          1 => 'نقدي',
          2 => 'آجل',
          3 => 'متعدد',
          0 => 'غير محدد',
          null => '—',
          _ => 'نوع $bt',
        };
    return SalesReportSlice(
      key: label,
      count: salesInt(json, 'count') ?? 0,
      amount: salesDouble(json, 'amount') ?? 0,
    );
  }

  factory SalesReportSlice.category(Map<String, dynamic> json) =>
      SalesReportSlice._from(json, 'category', isArabic: true);

  factory SalesReportSlice.period(
    Map<String, dynamic> json,
  ) => SalesReportSlice(
    key: salesPlainText(json, 'period') ?? salesPlainText(json, 'month') ?? '',
    count: salesInt(json, 'count') ?? 0,
    amount: salesDouble(json, 'amount') ?? 0,
  );

  factory SalesReportSlice.month(Map<String, dynamic> json) =>
      SalesReportSlice.period(json);
}

/// أعلى الأصناف أو العملاء — اسم وعدد وكمية وقيمة.
/// A top item or customer — a name, sales count, quantity and amount.
class SalesReportRank {
  final String label;
  final double value;
  final int count;
  final int billsCount;
  final double qty;

  const SalesReportRank({
    required this.label,
    this.value = 0,
    this.count = 0,
    this.billsCount = 0,
    this.qty = 0,
  });

  factory SalesReportRank.item(Map<String, dynamic> json) {
    final qty = salesDouble(json, 'qty') ?? 0;
    final billsCount = salesInt(json, 'bills_count') ?? 0;
    return SalesReportRank(
      label:
          salesText(json, 'sanf_name') ??
          (salesInt(json, 'sanf_no')?.toString() ?? '—'),
      value: salesDouble(json, 'amount') ?? 0,
      count: billsCount > 0 ? billsCount : qty.toInt(),
      billsCount: billsCount,
      qty: qty,
    );
  }

  factory SalesReportRank.customer(Map<String, dynamic> json) =>
      SalesReportRank(
        label: salesText(json, 'cust_name') ?? '—',
        value: salesDouble(json, 'amount') ?? 0,
        count: salesInt(json, 'count') ?? 0,
      );
}

/// إحصائية مجموعة رئيسية أو فرعية — اسم وعدد المبيعات وصافي المبلغ.
/// A main/sub group breakdown row — name, sales count and net amount.
class SalesReportGroupStat {
  final int id;
  final String name;
  final int salesCount;
  final double netAmount;

  const SalesReportGroupStat({
    required this.id,
    required this.name,
    this.salesCount = 0,
    this.netAmount = 0,
  });

  factory SalesReportGroupStat.fromJson(Map<String, dynamic> json) {
    return SalesReportGroupStat(
      id: salesInt(json, 'id') ?? 0,
      name: salesText(json, 'name') ?? '—',
      salesCount: salesInt(json, 'sales_count') ?? 0,
      netAmount: salesDouble(json, 'net_amount') ?? 0,
    );
  }
}

/// صف تفصيلي واحد في جدول الفواتير / one row in the report's invoice detail table.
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

/// صف تفصيلي واحد في جدول مردودات المبيعات / one row in the report's returns detail table.
class SalesReportReturnRow {
  final int returnNo;
  final int year;
  final String? date;
  final String custName;
  final double? total;
  final double? discount;
  final double? net;
  final int? billType;

  const SalesReportReturnRow({
    required this.returnNo,
    required this.year,
    this.date,
    this.custName = '',
    this.total,
    this.discount,
    this.net,
    this.billType,
  });

  factory SalesReportReturnRow.fromJson(Map<String, dynamic> json) {
    return SalesReportReturnRow(
      returnNo: salesInt(json, 'return_no') ?? 0,
      year: salesInt(json, 'year') ?? 0,
      date: salesPlainText(json, 'date'),
      custName: salesText(json, 'cust_name') ?? '',
      total: salesDouble(json, 'total'),
      discount: salesDouble(json, 'discount'),
      net: salesDouble(json, 'net'),
      billType: salesInt(json, 'bill_type'),
    );
  }

  String get referenceLabel => '$returnNo / $year';

  String get billTypeLabel => switch (billType) {
    1 => 'نقدي',
    2 => 'آجل',
    3 => 'متعدد',
    null => '—',
    _ => 'نوع $billType',
  };
}

/// تقرير المبيعات الكامل: ملخّص + شرائح + مجموعات + تصنيفات + جداول الفواتير والمردودات.
/// The full sales report: summary + slices + group stats + rankings + invoice & return tables.
class SalesReport {
  final SalesReportSummary summary;
  final List<SalesReportSlice> byStatus;
  final List<SalesReportSlice> byBillType;
  final List<SalesReportSlice> byCategory;
  final List<SalesReportSlice> byPeriod;
  final Map<String, List<SalesReportSlice>> byPeriods;
  final String periodType;
  final List<SalesReportGroupStat> mainGroupsStats;
  final List<SalesReportGroupStat> subGroupsStats;
  final List<SalesReportRank> topItems;
  final List<SalesReportRank> topCustomers;
  final List<SalesReportRow> rows;
  final List<SalesReportReturnRow> returnRows;

  const SalesReport({
    this.summary = SalesReportSummary.empty,
    this.byStatus = const [],
    this.byBillType = const [],
    this.byCategory = const [],
    this.byPeriod = const [],
    this.byPeriods = const {},
    this.periodType = 'monthly',
    this.mainGroupsStats = const [],
    this.subGroupsStats = const [],
    this.topItems = const [],
    this.topCustomers = const [],
    this.rows = const [],
    this.returnRows = const [],
  });

  List<SalesReportSlice> get byMonth => byPeriod;

  List<SalesReportSlice> slicesForPeriod(String type) =>
      byPeriods[type] ?? byPeriod;

  SalesReport withPeriodType(String type) {
    return SalesReport(
      summary: summary,
      byStatus: byStatus,
      byBillType: byBillType,
      byCategory: byCategory,
      byPeriod: byPeriods[type] ?? byPeriod,
      byPeriods: byPeriods,
      periodType: type,
      mainGroupsStats: mainGroupsStats,
      subGroupsStats: subGroupsStats,
      topItems: topItems,
      topCustomers: topCustomers,
      rows: rows,
      returnRows: returnRows,
    );
  }

  factory SalesReport.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> list(String key) =>
        (json[key] as List? ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();

    final periodRows = list('by_period');
    final fallbackMonthRows =
        periodRows.isNotEmpty ? periodRows : list('by_month');

    final rawPeriods = json['by_periods'];
    final parsedPeriods = <String, List<SalesReportSlice>>{};
    if (rawPeriods is Map) {
      for (final entry in rawPeriods.entries) {
        final k = entry.key.toString();
        final v = entry.value;
        if (v is List) {
          parsedPeriods[k] =
              v
                  .whereType<Map>()
                  .map(
                    (e) =>
                        SalesReportSlice.period(Map<String, dynamic>.from(e)),
                  )
                  .toList();
        }
      }
    }

    return SalesReport(
      summary: SalesReportSummary.fromJson(
        Map<String, dynamic>.from(json['summary'] as Map? ?? const {}),
      ),
      byStatus: list('by_status').map(SalesReportSlice.status).toList(),
      byBillType: list('by_bill_type').map(SalesReportSlice.billType).toList(),
      byCategory: list('by_category').map(SalesReportSlice.category).toList(),
      byPeriod: fallbackMonthRows.map(SalesReportSlice.period).toList(),
      byPeriods: parsedPeriods,
      periodType: salesPlainText(json, 'period_type') ?? 'monthly',
      mainGroupsStats:
          list('main_groups_stats').map(SalesReportGroupStat.fromJson).toList(),
      subGroupsStats:
          list('sub_groups_stats').map(SalesReportGroupStat.fromJson).toList(),
      topItems: list('top_items').map(SalesReportRank.item).toList(),
      topCustomers:
          list('top_customers').map(SalesReportRank.customer).toList(),
      rows: list('rows').map(SalesReportRow.fromJson).toList(),
      returnRows:
          list('return_rows').map(SalesReportReturnRow.fromJson).toList(),
    );
  }
}
