import 'purchase_parse.dart';

/// خيارات فلترة قائمة الفواتير
/// The invoice-list filter facets.
class PurchaseFilterOptions {
  const PurchaseFilterOptions({
    required this.years,
    required this.billTypes,
    required this.stores,
    required this.currencies,
    required this.suppliers,
  });

  factory PurchaseFilterOptions.fromJson(Map<String, dynamic> json) {
    return PurchaseFilterOptions(
      years: _ints(purchaseField(json, 'years')),
      billTypes: _ints(purchaseField(json, 'bill_types')),
      stores: _ints(purchaseField(json, 'stores')),
      currencies: _ints(purchaseField(json, 'currencies')),
      suppliers: purchaseList(purchaseField(json, 'suppliers'))
          .map(SupplierFacet.fromJson)
          .toList(),
    );
  }

  final List<int> years;
  final List<int> billTypes;
  final List<int> stores;
  final List<int> currencies;
  final List<SupplierFacet> suppliers;

  static List<int> _ints(dynamic value) {
    if (value is! List) return const [];
    return value.map((e) => e is int ? e : int.tryParse('$e')).whereType<int>().toList();
  }
}

/// مورد في فلتر القائمة
/// A supplier facet in the list filter.
class SupplierFacet {
  const SupplierFacet({required this.provNo, required this.name});

  factory SupplierFacet.fromJson(Map<String, dynamic> json) => SupplierFacet(
    provNo: purchaseInt(json, 'prov_no') ?? 0,
    name: purchaseText(json, 'name') ?? '—',
  );

  final int provNo;
  final String name;
}

/// ملخص تقرير المشتريات بمعادل الريال
/// The purchases report summary in riyal equivalents.
class PurchaseReportSummary {
  const PurchaseReportSummary({
    required this.invoiceCount,
    required this.invoiceTotal,
    required this.invoiceNet,
    required this.invoiceNetBase,
    required this.returnCount,
    required this.returnNet,
    required this.returnNetBase,
    required this.net,
    required this.netBase,
    required this.averageInvoice,
  });

  factory PurchaseReportSummary.fromJson(Map<String, dynamic> json) {
    return PurchaseReportSummary(
      invoiceCount: purchaseInt(json, 'invoice_count') ?? 0,
      invoiceTotal: purchaseDouble(json, 'invoice_total') ?? 0,
      invoiceNet: purchaseDouble(json, 'invoice_net') ?? 0,
      invoiceNetBase: purchaseDouble(json, 'invoice_net_base') ?? 0,
      returnCount: purchaseInt(json, 'return_count') ?? 0,
      returnNet: purchaseDouble(json, 'return_net') ?? 0,
      returnNetBase: purchaseDouble(json, 'return_net_base') ?? 0,
      net: purchaseDouble(json, 'net') ?? 0,
      netBase: purchaseDouble(json, 'net_base') ?? 0,
      averageInvoice: purchaseDouble(json, 'average_invoice') ?? 0,
    );
  }

  final int invoiceCount;
  final double invoiceTotal;
  final double invoiceNet;
  final double invoiceNetBase;
  final int returnCount;
  final double returnNet;
  final double returnNetBase;
  final double net;
  final double netBase;
  final double averageInvoice;
}

/// نقطة في السلسلة الشهرية
/// A point on the monthly series.
class PurchaseMonthlyPoint {
  const PurchaseMonthlyPoint({
    required this.month,
    required this.invoiceCount,
    required this.invoiceBase,
    required this.returnCount,
    required this.returnBase,
    required this.netBase,
  });

  factory PurchaseMonthlyPoint.fromJson(Map<String, dynamic> json) {
    return PurchaseMonthlyPoint(
      month: purchasePlainText(json, 'month') ?? '',
      invoiceCount: purchaseInt(json, 'invoice_count') ?? 0,
      invoiceBase: purchaseDouble(json, 'invoice_base') ?? 0,
      returnCount: purchaseInt(json, 'return_count') ?? 0,
      returnBase: purchaseDouble(json, 'return_base') ?? 0,
      netBase: purchaseDouble(json, 'net_base') ?? 0,
    );
  }

  final String month;
  final int invoiceCount;
  final double invoiceBase;
  final int returnCount;
  final double returnBase;
  final double netBase;

  String get label => month;
}

/// توزيع حسب المورد
/// A per-supplier slice.
class PurchaseSupplierSlice {
  const PurchaseSupplierSlice({
    required this.accNo,
    required this.name,
    required this.invoiceCount,
    required this.invoiceBase,
    required this.returnCount,
    required this.returnBase,
    required this.netBase,
  });

  factory PurchaseSupplierSlice.fromJson(Map<String, dynamic> json) {
    return PurchaseSupplierSlice(
      accNo: purchaseInt(json, 'acc_no') ?? 0,
      name: purchaseText(json, 'name') ?? '—',
      invoiceCount: purchaseInt(json, 'invoice_count') ?? 0,
      invoiceBase: purchaseDouble(json, 'invoice_base') ?? 0,
      returnCount: purchaseInt(json, 'return_count') ?? 0,
      returnBase: purchaseDouble(json, 'return_base') ?? 0,
      netBase: purchaseDouble(json, 'net_base') ?? 0,
    );
  }

  final int accNo;
  final String name;
  final int invoiceCount;
  final double invoiceBase;
  final int returnCount;
  final double returnBase;
  final double netBase;
}

/// توزيع حسب نوع السداد
/// A per-payment-type slice.
class PurchaseTypeSlice {
  const PurchaseTypeSlice({
    required this.billType,
    required this.invoiceCount,
    required this.invoiceBase,
    required this.returnCount,
    required this.returnBase,
  });

  factory PurchaseTypeSlice.fromJson(Map<String, dynamic> json) {
    return PurchaseTypeSlice(
      billType: purchaseInt(json, 'bill_type') ?? 1,
      invoiceCount: purchaseInt(json, 'invoice_count') ?? 0,
      invoiceBase: purchaseDouble(json, 'invoice_base') ?? 0,
      returnCount: purchaseInt(json, 'return_count') ?? 0,
      returnBase: purchaseDouble(json, 'return_base') ?? 0,
    );
  }

  final int billType;
  final int invoiceCount;
  final double invoiceBase;
  final int returnCount;
  final double returnBase;

  String get label => billType == 1 ? 'نقدي' : 'آجل';
}

/// توزيع حسب العملة الأصلية
/// A per-currency slice.
class PurchaseCurrencySlice {
  const PurchaseCurrencySlice({
    required this.curNo,
    required this.invoiceCount,
    required this.invoiceAmount,
    required this.invoiceBase,
    required this.returnCount,
    required this.returnAmount,
    required this.returnBase,
  });

  factory PurchaseCurrencySlice.fromJson(Map<String, dynamic> json) {
    return PurchaseCurrencySlice(
      curNo: purchaseInt(json, 'cur_no') ?? 1,
      invoiceCount: purchaseInt(json, 'invoice_count') ?? 0,
      invoiceAmount: purchaseDouble(json, 'invoice_amount') ?? 0,
      invoiceBase: purchaseDouble(json, 'invoice_base') ?? 0,
      returnCount: purchaseInt(json, 'return_count') ?? 0,
      returnAmount: purchaseDouble(json, 'return_amount') ?? 0,
      returnBase: purchaseDouble(json, 'return_base') ?? 0,
    );
  }

  final int curNo;
  final int invoiceCount;
  final double invoiceAmount;
  final double invoiceBase;
  final int returnCount;
  final double returnAmount;
  final double returnBase;
}

/// صنف في أعلى الأصناف حركة
/// An item in the top-movement list.
class PurchaseTopItem {
  const PurchaseTopItem({
    required this.sanfNo,
    required this.name,
    required this.purchasedQty,
    required this.purchasedBase,
    required this.returnedQty,
    required this.returnedBase,
    required this.netQty,
    required this.netBase,
  });

  factory PurchaseTopItem.fromJson(Map<String, dynamic> json) {
    return PurchaseTopItem(
      sanfNo: purchaseInt(json, 'sanf_no') ?? 0,
      name: purchaseText(json, 'name') ?? '—',
      purchasedQty: purchaseDouble(json, 'purchased_qty') ?? 0,
      purchasedBase: purchaseDouble(json, 'purchased_base') ?? 0,
      returnedQty: purchaseDouble(json, 'returned_qty') ?? 0,
      returnedBase: purchaseDouble(json, 'returned_base') ?? 0,
      netQty: purchaseDouble(json, 'net_qty') ?? 0,
      netBase: purchaseDouble(json, 'net_base') ?? 0,
    );
  }

  final int sanfNo;
  final String name;
  final double purchasedQty;
  final double purchasedBase;
  final double returnedQty;
  final double returnedBase;
  final double netQty;
  final double netBase;
}

/// مستند في جدول التقرير — فاتورة أو مردود بشكل موحّد
/// A document in the report table — an invoice or a return, uniformly shaped.
class PurchaseReportDocument {
  const PurchaseReportDocument({
    required this.kind,
    required this.docNo,
    required this.docYear,
    required this.billType,
    required this.date,
    required this.provName,
    required this.curNo,
    required this.curPrice,
    required this.total,
    required this.discount,
    required this.net,
    required this.netBase,
    required this.entryNo,
    required this.manualNo,
    required this.linkNo,
    required this.linkYear,
    required this.details,
  });

  factory PurchaseReportDocument.fromJson(Map<String, dynamic> json) {
    return PurchaseReportDocument(
      kind: purchasePlainText(json, 'kind') ?? 'invoice',
      docNo: purchaseInt(json, 'doc_no') ?? 0,
      docYear: purchaseInt(json, 'doc_year') ?? 0,
      billType: purchaseInt(json, 'bill_type') ?? 1,
      date: purchasePlainText(json, 'date'),
      provName: purchaseText(json, 'prov_name'),
      curNo: purchaseInt(json, 'cur_no') ?? 1,
      curPrice: purchaseDouble(json, 'cur_price') ?? 1,
      total: purchaseDouble(json, 'total') ?? 0,
      discount: purchaseDouble(json, 'discount') ?? 0,
      net: purchaseDouble(json, 'net') ?? 0,
      netBase: purchaseDouble(json, 'net_base') ?? 0,
      entryNo: purchaseInt(json, 'entry_no'),
      manualNo: purchaseInt(json, 'manual_no'),
      linkNo: purchaseInt(json, 'link_no'),
      linkYear: purchaseInt(json, 'link_year'),
      details: purchaseText(json, 'details'),
    );
  }

  final String kind;
  final int docNo;
  final int docYear;
  final int billType;
  final String? date;
  final String? provName;
  final int curNo;
  final double curPrice;
  final double total;
  final double discount;
  final double net;
  final double netBase;
  final int? entryNo;
  final int? manualNo;
  final int? linkNo;
  final int? linkYear;
  final String? details;

  bool get isReturn => kind == 'return';

  String get kindLabel => isReturn ? 'مردود' : 'فاتورة';

  String get typeLabel => billType == 1 ? 'نقدي' : 'آجل';
}

/// تقرير المشتريات كاملاً
/// The full purchases report.
class PurchaseReport {
  const PurchaseReport({
    required this.summary,
    required this.monthly,
    required this.suppliers,
    required this.types,
    required this.currencies,
    required this.topItems,
    required this.documents,
  });

  factory PurchaseReport.fromJson(Map<String, dynamic> json) {
    final summary = purchaseField(json, 'summary');

    return PurchaseReport(
      summary: summary is Map
          ? PurchaseReportSummary.fromJson(summary.cast<String, dynamic>())
          : const PurchaseReportSummary(
              invoiceCount: 0,
              invoiceTotal: 0,
              invoiceNet: 0,
              invoiceNetBase: 0,
              returnCount: 0,
              returnNet: 0,
              returnNetBase: 0,
              net: 0,
              netBase: 0,
              averageInvoice: 0,
            ),
      monthly: purchaseList(purchaseField(json, 'monthly'))
          .map(PurchaseMonthlyPoint.fromJson)
          .toList(),
      suppliers: purchaseList(purchaseField(json, 'suppliers'))
          .map(PurchaseSupplierSlice.fromJson)
          .toList(),
      types: purchaseList(purchaseField(json, 'types'))
          .map(PurchaseTypeSlice.fromJson)
          .toList(),
      currencies: purchaseList(purchaseField(json, 'currencies'))
          .map(PurchaseCurrencySlice.fromJson)
          .toList(),
      topItems: purchaseList(purchaseField(json, 'top_items'))
          .map(PurchaseTopItem.fromJson)
          .toList(),
      documents: purchaseList(purchaseField(json, 'documents'))
          .map(PurchaseReportDocument.fromJson)
          .toList(),
    );
  }

  final PurchaseReportSummary summary;
  final List<PurchaseMonthlyPoint> monthly;
  final List<PurchaseSupplierSlice> suppliers;
  final List<PurchaseTypeSlice> types;
  final List<PurchaseCurrencySlice> currencies;
  final List<PurchaseTopItem> topItems;
  final List<PurchaseReportDocument> documents;
}
