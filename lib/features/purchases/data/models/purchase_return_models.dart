import 'purchase_invoice_models.dart' show PurchaseBillKey;
import 'purchase_parse.dart';

/// صف مردود في القائمة
/// A return row in the list.
class PurchaseReturnSummary {
  const PurchaseReturnSummary({
    required this.returnNo,
    required this.year,
    required this.billNo,
    required this.billYear,
    required this.billType,
    this.manualReturnNo,
    required this.date,
    required this.provName,
    required this.storeNo,
    required this.storeName,
    required this.total,
    required this.discount,
    required this.net,
    required this.curNo,
    required this.curPrice,
    required this.netBase,
    required this.entryNo,
    required this.posted,
    required this.itemsCount,
    required this.curName,
  });

  factory PurchaseReturnSummary.fromJson(Map<String, dynamic> json) {
    return PurchaseReturnSummary(
      returnNo: purchaseInt(json, 'return_no') ?? 0,
      year: purchaseInt(json, 'year') ?? 0,
      billNo: purchaseInt(json, 'bill_no'),
      billYear: purchaseInt(json, 'bill_year'),
      billType: purchaseInt(json, 'bill_type') ?? 1,
      manualReturnNo: purchaseInt(json, 'manual_return_no'),
      date: purchaseDate(json, 'date'),
      provName: purchaseText(json, 'prov_name'),
      storeNo: purchaseInt(json, 'store_no'),
      storeName: purchaseText(json, 'store_name'),
      total: purchaseDouble(json, 'total') ?? 0,
      discount: purchaseDouble(json, 'discount') ?? 0,
      net: purchaseDouble(json, 'net') ?? 0,
      curNo: purchaseInt(json, 'cur_no') ?? 1,
      curPrice: purchaseDouble(json, 'cur_price') ?? 1,
      netBase: purchaseDouble(json, 'net_base') ?? 0,
      entryNo: purchaseInt(json, 'entry_no'),
      posted: purchaseField(json, 'posted') == true,
      itemsCount: purchaseInt(json, 'items_count') ?? 0,
      curName: purchaseText(json, 'cur_name'),
    );
  }

  final int returnNo;
  final int year;
  final int? billNo;
  final int? billYear;
  final int billType;
  final int? manualReturnNo;
  final DateTime? date;
  final String? provName;
  final int? storeNo;
  final String? storeName;
  final double total;
  final double discount;
  final double net;
  final int curNo;
  final double curPrice;
  final double netBase;
  final int? entryNo;
  final bool posted;

  /// عدد سطور المردود / the return's real line count.
  final int itemsCount;

  /// اسم العملة الأصلي من ACCOUNTS.CURRENCY / the original currency name.
  final String? curName;

  PurchaseBillKey get key => PurchaseBillKey(billNo: returnNo, year: year);

  /// الرقم المميز في عنوان المردود: الرقم اليدوي أولاً ثم رقم النظام.
  /// The distinctive return title: the manual number first, the system number second.
  String get titleLabel => '${manualReturnNo ?? returnNo} / $year';

  PurchaseBillKey? get invoiceKey => billNo == null || billYear == null
      ? null
      : PurchaseBillKey(billNo: billNo!, year: billYear!);

  String get typeLabel => billType == 1 ? 'نقدية' : 'آجلة';
}

/// سطر مردود
/// A return line.
class PurchaseReturnLine {
  const PurchaseReturnLine({
    required this.seq,
    required this.sanfNo,
    required this.sanfName,
    required this.sanfDno,
    required this.subName,
    required this.cap,
    required this.qty,
    required this.pcs,
    required this.price,
    required this.total,
    required this.discountRate,
    required this.discount,
    required this.stkCost,
    required this.seqSales,
  });

  factory PurchaseReturnLine.fromJson(Map<String, dynamic> json) {
    return PurchaseReturnLine(
      seq: purchaseInt(json, 'seq'),
      sanfNo: purchaseInt(json, 'sanf_no') ?? 0,
      sanfName: purchaseText(json, 'sanf_name'),
      sanfDno: purchaseInt(json, 'sanf_dno') ?? 0,
      subName: purchaseText(json, 'sub_name'),
      cap: purchaseDouble(json, 'cap') ?? 1,
      qty: purchaseDouble(json, 'qty') ?? 0,
      pcs: purchaseDouble(json, 'pcs') ?? 0,
      price: purchaseDouble(json, 'price') ?? 0,
      total: purchaseDouble(json, 'total') ?? 0,
      discountRate: purchaseDouble(json, 'discount_rate') ?? 0,
      discount: purchaseDouble(json, 'discount') ?? 0,
      stkCost: purchaseDouble(json, 'stk_cost') ?? 0,
      seqSales: purchaseInt(json, 'seq_sales'),
    );
  }

  final int? seq;
  final int sanfNo;
  final String? sanfName;
  final int sanfDno;
  final String? subName;
  final double cap;
  final double qty;
  final double pcs;
  final double price;
  final double total;
  final double discountRate;
  final double discount;
  final double stkCost;
  final int? seqSales;

  /// اسم الصنف الفرعي هو المعروض؛ والرئيسي احتياط عند غيابه.
  /// The sub-item name is displayed; the main name is the fallback.
  String get displayName {
    final sub = subName?.trim();
    if (sub != null && sub.isNotEmpty) return sub;
    return sanfName?.trim().isNotEmpty == true ? sanfName! : '—';
  }
}

/// مردود كامل مع سطوره
/// A full return with its lines.
class PurchaseReturnDetail {
  const PurchaseReturnDetail({
    required this.returnNo,
    required this.year,
    required this.billNo,
    required this.billYear,
    required this.billType,
    this.manualReturnNo,
    required this.date,
    required this.provName,
    required this.storeNo,
    required this.accNo,
    required this.accNo1,
    required this.curNo,
    required this.curPrice,
    required this.total,
    required this.discount,
    required this.net,
    required this.netBase,
    required this.entryNo,
    required this.posted,
    required this.details,
    required this.createdByName,
    required this.lines,
  });

  factory PurchaseReturnDetail.fromJson(Map<String, dynamic> json) {
    return PurchaseReturnDetail(
      returnNo: purchaseInt(json, 'return_no') ?? 0,
      year: purchaseInt(json, 'year') ?? 0,
      billNo: purchaseInt(json, 'bill_no'),
      billYear: purchaseInt(json, 'bill_year'),
      billType: purchaseInt(json, 'bill_type') ?? 1,
      manualReturnNo: purchaseInt(json, 'manual_return_no'),
      date: purchaseDate(json, 'date'),
      provName: purchaseText(json, 'prov_name'),
      storeNo: purchaseInt(json, 'store_no'),
      accNo: purchaseInt(json, 'acc_no'),
      accNo1: purchaseInt(json, 'acc_no1'),
      curNo: purchaseInt(json, 'cur_no') ?? 1,
      curPrice: purchaseDouble(json, 'cur_price') ?? 1,
      total: purchaseDouble(json, 'total') ?? 0,
      discount: purchaseDouble(json, 'discount') ?? 0,
      net: purchaseDouble(json, 'net') ?? 0,
      netBase: purchaseDouble(json, 'net_base') ?? 0,
      entryNo: purchaseInt(json, 'entry_no'),
      posted: purchaseField(json, 'posted') == true,
      details: purchaseText(json, 'details'),
      createdByName: purchaseText(json, 'created_by_name'),
      lines: purchaseList(purchaseField(json, 'lines'))
          .map(PurchaseReturnLine.fromJson)
          .toList(),
    );
  }

  final int returnNo;
  final int year;
  final int? billNo;
  final int? billYear;
  final int billType;
  final int? manualReturnNo;
  final DateTime? date;
  final String? provName;
  final int? storeNo;
  final int? accNo;
  final int? accNo1;
  final int curNo;
  final double curPrice;
  final double total;
  final double discount;
  final double net;
  final double netBase;
  final int? entryNo;
  final bool posted;
  final String? details;
  final String? createdByName;
  final List<PurchaseReturnLine> lines;

  PurchaseBillKey get key => PurchaseBillKey(billNo: returnNo, year: year);

  /// الرقم المميز في عنوان المردود: الرقم اليدوي أولاً ثم رقم النظام.
  /// The distinctive return title: the manual number first, the system number second.
  String get titleLabel => '${manualReturnNo ?? returnNo} / $year';

  String get typeLabel => billType == 1 ? 'نقدية' : 'آجلة';
}
