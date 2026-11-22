import 'purchase_parse.dart';

/// هوية فاتورة مبيعات/مشتريات مركّبة: الرقم وحده يتكرر كل سنة
/// A purchase invoice's composite identity — the number alone repeats every year.
class PurchaseBillKey {
  const PurchaseBillKey({required this.billNo, required this.year});

  final int billNo;
  final int year;

  String get label => '$billNo / $year';

  @override
  bool operator ==(Object other) =>
      other is PurchaseBillKey && other.billNo == billNo && other.year == year;

  @override
  int get hashCode => Object.hash(billNo, year);
}

/// صف فاتورة في القائمة
/// An invoice row in the list.
class PurchaseInvoiceSummary {
  const PurchaseInvoiceSummary({
    required this.billNo,
    required this.year,
    required this.billType,
    required this.date,
    required this.manualBillNo,
    required this.provBill,
    required this.provNo,
    required this.provName,
    required this.storeNo,
    required this.storeName,
    required this.accNo1,
    required this.total,
    required this.discount,
    required this.net,
    required this.curNo1,
    required this.curPrice1,
    required this.netBase,
    required this.entryNo,
    required this.posted,
    required this.returnCount,
    required this.branchNo,
    required this.itemsCount,
    required this.curName,
  });

  factory PurchaseInvoiceSummary.fromJson(Map<String, dynamic> json) {
    return PurchaseInvoiceSummary(
      billNo: purchaseInt(json, 'bill_no') ?? 0,
      year: purchaseInt(json, 'year') ?? 0,
      billType: purchaseInt(json, 'bill_type') ?? 1,
      date: purchaseDate(json, 'date'),
      manualBillNo: purchaseInt(json, 'manual_bill_no'),
      provBill: purchasePlainText(json, 'prov_bill'),
      provNo: purchaseInt(json, 'prov_no'),
      provName: purchaseText(json, 'prov_name'),
      storeNo: purchaseInt(json, 'store_no'),
      storeName: purchaseText(json, 'store_name'),
      accNo1: purchaseInt(json, 'acc_no1'),
      total: purchaseDouble(json, 'total') ?? 0,
      discount: purchaseDouble(json, 'discount') ?? 0,
      net: purchaseDouble(json, 'net') ?? 0,
      curNo1: purchaseInt(json, 'cur_no1') ?? 1,
      curPrice1: purchaseDouble(json, 'cur_price1') ?? 1,
      netBase: purchaseDouble(json, 'net_base') ?? 0,
      entryNo: purchaseInt(json, 'entry_no'),
      posted: purchaseField(json, 'posted') == true,
      returnCount: purchaseInt(json, 'return_count') ?? 0,
      branchNo: purchaseInt(json, 'branch_no'),
      itemsCount: purchaseInt(json, 'items_count') ?? 0,
      curName: purchaseText(json, 'cur_name'),
    );
  }

  final int billNo;
  final int year;
  final int billType;
  final DateTime? date;
  final int? manualBillNo;
  final String? provBill;
  final int? provNo;
  final String? provName;
  final int? storeNo;
  final String? storeName;
  final int? accNo1;
  final double total;
  final double discount;
  final double net;
  final int curNo1;
  final double curPrice1;
  final double netBase;
  final int? entryNo;
  final bool posted;
  final int returnCount;
  final int? branchNo;

  /// عدد سطور الفاتورة — يُحسب من BUY_DETAILES لا من SANF_NUMS (قيمته 1 تاريخياً).
  /// The real line count, computed from BUY_DETAILES (SANF_NUMS is literally 1 in legacy rows).
  final int itemsCount;

  /// اسم العملة الأصلي من جدول ACCOUNTS.CURRENCY.
  /// The original currency name straight from ACCOUNTS.CURRENCY.
  final String? curName;

  PurchaseBillKey get key => PurchaseBillKey(billNo: billNo, year: year);

  /// الرقم المميز في العنوان: الرقم اليدوي أولاً ثم رقم النظام.
  /// The distinctive title number: the manual number first, the system number second.
  String get titleLabel => '${manualBillNo ?? billNo} / $year';

  bool get isCash => billType == 1;

  String get typeLabel => isCash ? 'نقدي' : 'آجل';
}

/// سطر فاتورة في الاستعراض
/// An invoice line in the detail view.
class PurchaseInvoiceLine {
  const PurchaseInvoiceLine({
    required this.seq,
    required this.sanfNo,
    required this.sanfName,
    required this.sanfDno,
    required this.subName,
    required this.barcode,
    required this.unitName,
    required this.qty,
    required this.cap,
    required this.pcs,
    required this.price,
    required this.total,
    required this.discountRate,
    required this.discount,
    required this.stkCost,
    required this.stkTot,
    required this.category,
    required this.styleNo,
    required this.colorNo,
  });

  factory PurchaseInvoiceLine.fromJson(Map<String, dynamic> json) {
    return PurchaseInvoiceLine(
      seq: purchaseInt(json, 'seq'),
      sanfNo: purchaseInt(json, 'sanf_no') ?? 0,
      sanfName: purchaseText(json, 'sanf_name'),
      sanfDno: purchaseInt(json, 'sanf_dno') ?? 0,
      subName: purchaseText(json, 'sub_name'),
      barcode: purchasePlainText(json, 'barcode'),
      unitName: purchaseText(json, 'unit_name'),
      qty: purchaseDouble(json, 'qty') ?? 0,
      cap: purchaseDouble(json, 'cap') ?? 1,
      pcs: purchaseDouble(json, 'pcs') ?? 0,
      price: purchaseDouble(json, 'price') ?? 0,
      total: purchaseDouble(json, 'total') ?? 0,
      discountRate: purchaseDouble(json, 'discount_rate') ?? 0,
      discount: purchaseDouble(json, 'discount') ?? 0,
      stkCost: purchaseDouble(json, 'stk_cost') ?? 0,
      stkTot: purchaseDouble(json, 'stk_tot') ?? 0,
      category: purchaseText(json, 'category'),
      styleNo: purchaseInt(json, 'style_no'),
      colorNo: purchaseInt(json, 'color_no'),
    );
  }

  final int? seq;
  final int sanfNo;
  final String? sanfName;
  final int sanfDno;
  final String? subName;
  final String? barcode;
  final String? unitName;
  final double qty;
  final double cap;
  final double pcs;
  final double price;
  final double total;
  final double discountRate;
  final double discount;
  final double stkCost;
  final double stkTot;
  final String? category;
  final int? styleNo;
  final int? colorNo;

  /// اسم الصنف الفرعي هو المعروض؛ والرئيسي احتياط عند غيابه.
  /// The sub-item name is displayed; the main name is the fallback when it is absent.
  String get displayName {
    final sub = subName?.trim();
    if (sub != null && sub.isNotEmpty) return sub;
    return sanfName?.trim().isNotEmpty == true ? sanfName! : '—';
  }
}

/// مردود مرتبط بفاتورة (بطاقة مختصرة)
/// A return linked to an invoice (compact row).
class PurchaseLinkedReturn {
  const PurchaseLinkedReturn({
    required this.returnNo,
    required this.year,
    required this.date,
    required this.net,
    required this.entryNo,
  });

  factory PurchaseLinkedReturn.fromJson(Map<String, dynamic> json) {
    return PurchaseLinkedReturn(
      returnNo: purchaseInt(json, 'return_no') ?? 0,
      year: purchaseInt(json, 'year') ?? 0,
      date: purchaseDate(json, 'date'),
      net: purchaseDouble(json, 'net') ?? 0,
      entryNo: purchaseInt(json, 'entry_no'),
    );
  }

  final int returnNo;
  final int year;
  final DateTime? date;
  final double net;
  final int? entryNo;
}

/// فاتورة كاملة مع سطورها ومجاميعها
/// A full invoice with its lines and totals.
class PurchaseInvoiceDetail {
  const PurchaseInvoiceDetail({
    required this.billNo,
    required this.year,
    required this.billType,
    required this.date,
    required this.manualBillNo,
    required this.provBill,
    required this.provNo,
    required this.provName,
    required this.storeNo,
    required this.storeName,
    required this.storeIsStock,
    required this.accNo,
    required this.accName,
    required this.accNo1,
    required this.accName1,
    required this.curNo1,
    required this.curPrice1,
    required this.total,
    required this.discount,
    required this.net,
    required this.netBase,
    required this.entryNo,
    required this.posted,
    required this.details,
    required this.createdByName,
    required this.updatedByName,
    required this.lines,
    required this.returns,
    this.itemsCount = 0,
  });

  factory PurchaseInvoiceDetail.fromJson(Map<String, dynamic> json) {
    return PurchaseInvoiceDetail(
      billNo: purchaseInt(json, 'bill_no') ?? 0,
      year: purchaseInt(json, 'year') ?? 0,
      billType: purchaseInt(json, 'bill_type') ?? 1,
      date: purchaseDate(json, 'date'),
      manualBillNo: purchaseInt(json, 'manual_bill_no'),
      provBill: purchasePlainText(json, 'prov_bill'),
      provNo: purchaseInt(json, 'prov_no'),
      provName: purchaseText(json, 'prov_name'),
      storeNo: purchaseInt(json, 'store_no'),
      storeName: purchaseText(json, 'store_name'),
      storeIsStock: purchaseField(json, 'store_is_stock') == true,
      accNo: purchaseInt(json, 'acc_no'),
      accName: purchaseText(json, 'acc_name'),
      accNo1: purchaseInt(json, 'acc_no1'),
      accName1: purchaseText(json, 'acc_name1'),
      curNo1: purchaseInt(json, 'cur_no1') ?? 1,
      curPrice1: purchaseDouble(json, 'cur_price1') ?? 1,
      total: purchaseDouble(json, 'total') ?? 0,
      discount: purchaseDouble(json, 'discount') ?? 0,
      net: purchaseDouble(json, 'net') ?? 0,
      netBase: purchaseDouble(json, 'net_base') ?? 0,
      entryNo: purchaseInt(json, 'entry_no'),
      posted: purchaseField(json, 'posted') == true,
      details: purchaseText(json, 'details'),
      createdByName: purchaseText(json, 'created_by_name'),
      updatedByName: purchaseText(json, 'updated_by_name'),
      lines: purchaseList(purchaseField(json, 'lines'))
          .map(PurchaseInvoiceLine.fromJson)
          .toList(),
      returns: purchaseList(purchaseField(json, 'returns'))
          .map(PurchaseLinkedReturn.fromJson)
          .toList(),
      itemsCount: purchaseInt(json, 'items_count') ?? 0,
    );
  }

  final int billNo;
  final int year;
  final int billType;
  final DateTime? date;
  final int? manualBillNo;
  final String? provBill;
  final int? provNo;
  final String? provName;
  final int? storeNo;
  final String? storeName;
  final bool storeIsStock;
  final int? accNo;
  final String? accName;
  final int? accNo1;
  final String? accName1;
  final int curNo1;
  final double curPrice1;
  final double total;
  final double discount;
  final double net;
  final double netBase;
  final int? entryNo;
  final bool posted;
  final String? details;
  final String? createdByName;
  final String? updatedByName;
  final List<PurchaseInvoiceLine> lines;
  final List<PurchaseLinkedReturn> returns;

  /// عدد سطور الفاتورة الفعلي / the invoice's real line count.
  final int itemsCount;

  PurchaseBillKey get key => PurchaseBillKey(billNo: billNo, year: year);

  /// الرقم المميز في العنوان: الرقم اليدوي أولاً ثم رقم النظام.
  /// The distinctive title number: the manual number first, the system number second.
  String get titleLabel => '${manualBillNo ?? billNo} / $year';

  bool get isCash => billType == 1;

  String get typeLabel => isCash ? 'نقدي' : 'آجل';

  bool get hasReturns => returns.isNotEmpty;
}

/// سطر قابل للرد — مجمَّع بمفتاح سطر المردود الخماسي
/// A returnable line — aggregated by the return line's five-column key.
class PurchaseReturnableLine {
  const PurchaseReturnableLine({
    required this.sanfNo,
    required this.sanfDno,
    required this.cap,
    required this.sanfName,
    required this.subName,
    required this.seqSales,
    required this.price,
    required this.category,
    required this.purchased,
    required this.returned,
    required this.remaining,
    required this.available,
  });

  factory PurchaseReturnableLine.fromJson(Map<String, dynamic> json) {
    return PurchaseReturnableLine(
      sanfNo: purchaseInt(json, 'sanf_no') ?? 0,
      sanfDno: purchaseInt(json, 'sanf_dno') ?? 0,
      cap: purchaseDouble(json, 'cap') ?? 1,
      sanfName: purchaseText(json, 'sanf_name'),
      subName: purchaseText(json, 'sub_name'),
      seqSales: purchaseInt(json, 'seq_sales'),
      price: purchaseDouble(json, 'price') ?? 0,
      category: purchaseText(json, 'category'),
      purchased: purchaseDouble(json, 'purchased') ?? 0,
      returned: purchaseDouble(json, 'returned') ?? 0,
      remaining: purchaseDouble(json, 'remaining') ?? 0,
      available: purchaseDouble(json, 'available'),
    );
  }

  final int sanfNo;
  final int sanfDno;
  final double cap;
  final String? sanfName;
  final String? subName;
  final int? seqSales;
  final double price;
  final String? category;
  final double purchased;
  final double returned;
  final double remaining;

  /// المتاح في المخزن — null للمخازن المستثناة التي لا رصيد لها
  /// On hand in the store — null for excluded stores that carry no balance.
  final double? available;

  String get key => '$sanfNo|$sanfDno|$cap';

  /// هل يسمح المتاح بردّ كل المتبقي؟
  /// Does the store hold enough to return all of the remainder?
  bool get canReturnAll =>
      available == null || available! + 0.0001 >= remaining;
}

/// سطور فاتورة قابلة للرد + رأس مختصر عنها
/// An invoice's returnable lines plus the compact header they inherit.
class PurchaseReturnableInvoice {
  const PurchaseReturnableInvoice({
    required this.billNo,
    required this.year,
    required this.billType,
    required this.storeNo,
    required this.storeIsStock,
    required this.provNo,
    required this.provName,
    required this.accNo,
    required this.accNo1,
    required this.curNo,
    required this.curPrice,
    required this.manualBillNo,
    required this.lines,
  });

  factory PurchaseReturnableInvoice.fromJson(Map<String, dynamic> json) {
    return PurchaseReturnableInvoice(
      billNo: purchaseInt(json, 'bill_no') ?? 0,
      year: purchaseInt(json, 'year') ?? 0,
      billType: purchaseInt(json, 'bill_type') ?? 1,
      storeNo: purchaseInt(json, 'store_no'),
      storeIsStock: purchaseField(json, 'store_is_stock') == true,
      provNo: purchaseInt(json, 'prov_no'),
      provName: purchaseText(json, 'prov_name'),
      accNo: purchaseInt(json, 'acc_no'),
      accNo1: purchaseInt(json, 'acc_no1'),
      curNo: purchaseInt(json, 'cur_no') ?? 1,
      curPrice: purchaseDouble(json, 'cur_price') ?? 1,
      manualBillNo: purchaseInt(json, 'manual_bill_no'),
      lines: purchaseList(purchaseField(json, 'lines'))
          .map(PurchaseReturnableLine.fromJson)
          .toList(),
    );
  }

  final int billNo;
  final int year;
  final int billType;
  final int? storeNo;
  final bool storeIsStock;
  final int? provNo;
  final String? provName;
  final int? accNo;
  final int? accNo1;
  final int curNo;
  final double curPrice;
  final int? manualBillNo;
  final List<PurchaseReturnableLine> lines;

  PurchaseBillKey get key => PurchaseBillKey(billNo: billNo, year: year);
}
