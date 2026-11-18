import 'dart:math' as math;

import 'purchase_parse.dart';

/// خيار نوع فاتورة (نقدي/آجل)
/// A bill-type option (cash/credit).
class PurchaseTypeOption {
  const PurchaseTypeOption({required this.value, required this.label});

  factory PurchaseTypeOption.fromJson(Map<String, dynamic> json) =>
      PurchaseTypeOption(
        value: purchaseInt(json, 'value') ?? 1,
        label: purchaseText(json, 'label') ?? '',
      );

  final int value;
  final String label;
}

/// مخزن في منتَقي النموذج — `isStock` يمنع الإنشاء على مخزن مستثنى
/// A store in the form picker — isStock blocks creation on an excluded store.
class PurchaseStoreOption {
  const PurchaseStoreOption({
    required this.storeNo,
    required this.name,
    required this.invAccNo,
    required this.isStock,
  });

  factory PurchaseStoreOption.fromJson(Map<String, dynamic> json) =>
      PurchaseStoreOption(
        storeNo: purchaseInt(json, 'store_no') ?? 0,
        name: purchaseText(json, 'store_name') ?? '',
        invAccNo: purchaseInt(json, 'inv_acc_no'),
        isStock: purchaseField(json, 'is_stock') == true,
      );

  final int storeNo;
  final String name;
  final int? invAccNo;
  final bool isStock;
}

/// عملة مع أحدث سعر صرف مقترح
/// A currency with its latest suggested rate.
class PurchaseCurrencyOption {
  const PurchaseCurrencyOption({
    required this.curNo,
    required this.name,
    required this.price,
  });

  factory PurchaseCurrencyOption.fromJson(Map<String, dynamic> json) =>
      PurchaseCurrencyOption(
        curNo: purchaseInt(json, 'cur_no') ?? 1,
        name: purchaseText(json, 'cur_name') ?? '',
        price: purchaseDouble(json, 'price') ?? 1,
      );

  final int curNo;
  final String name;
  final double price;
}

/// حساب دفع نقدي (صندوق/بنك) مع عملته المشتقة من رقمه
/// A cash account with the currency encoded in its number.
class PurchaseCashAccount {
  const PurchaseCashAccount({
    required this.accNo,
    required this.name,
    required this.curNo,
  });

  factory PurchaseCashAccount.fromJson(Map<String, dynamic> json) =>
      PurchaseCashAccount(
        accNo: purchaseInt(json, 'acc_no') ?? 0,
        name: purchaseText(json, 'acc_name') ?? '',
        curNo: purchaseInt(json, 'cur_no') ?? 1,
      );

  final int accNo;
  final String name;
  final int curNo;
}

/// مراجع نموذج المشتريات كما يعيدها الخادم
/// The purchases form reference as the server returns it.
class PurchaseReference {
  const PurchaseReference({
    required this.types,
    required this.stores,
    required this.currencies,
    required this.cashAccounts,
    required this.branches,
    required this.maxLines,
    required this.stockAccount,
    required this.defaultBranch,
  });

  factory PurchaseReference.fromJson(Map<String, dynamic> json) {
    return PurchaseReference(
      types: purchaseList(purchaseField(json, 'bill_types'))
          .map(PurchaseTypeOption.fromJson)
          .toList(),
      stores: purchaseList(purchaseField(json, 'stores'))
          .map(PurchaseStoreOption.fromJson)
          .toList(),
      currencies: purchaseList(purchaseField(json, 'currencies'))
          .map(PurchaseCurrencyOption.fromJson)
          .toList(),
      cashAccounts: purchaseList(purchaseField(json, 'cash_accounts'))
          .map(PurchaseCashAccount.fromJson)
          .toList(),
      branches: purchaseList(purchaseField(json, 'branches'))
          .map((b) => purchaseInt(b, 'branch_no') ?? 0)
          .toList(),
      maxLines: purchaseInt(json, 'max_lines') ?? 200,
      stockAccount: purchaseInt(json, 'stock_account') ?? 12410001,
      defaultBranch: purchaseInt(json, 'default_branch') ?? 1,
    );
  }

  final List<PurchaseTypeOption> types;
  final List<PurchaseStoreOption> stores;
  final List<PurchaseCurrencyOption> currencies;
  final List<PurchaseCashAccount> cashAccounts;
  final List<int> branches;
  final int maxLines;
  final int stockAccount;
  final int defaultBranch;

  List<PurchaseStoreOption> get stockStores =>
      stores.where((s) => s.isStock).toList();

  PurchaseCurrencyOption? currency(int curNo) {
    for (final c in currencies) {
      if (c.curNo == curNo) return c;
    }
    return null;
  }
}

/// صنف في منتَقي السطور
/// An item in the line picker.
class PurchaseItemOption {
  const PurchaseItemOption({
    required this.sanfNo,
    required this.name,
    required this.cap,
    required this.cost,
    required this.price,
    required this.category,
    required this.subCount,
  });

  factory PurchaseItemOption.fromJson(Map<String, dynamic> json) =>
      PurchaseItemOption(
        sanfNo: purchaseInt(json, 'sanf_no') ?? 0,
        name: purchaseText(json, 'sanf_name') ?? '',
        cap: purchaseDouble(json, 'cap') ?? 1,
        cost: purchaseDouble(json, 'cost') ?? 0,
        price: purchaseDouble(json, 'price') ?? 0,
        category: purchaseText(json, 'category'),
        subCount: purchaseInt(json, 'sub_count') ?? 0,
      );

  final int sanfNo;
  final String name;
  final double cap;
  final double cost;
  final double price;
  final String? category;
  final int subCount;
}

/// صنف فرعي (باركود) في منتَقي السطور — إلزامي في المشتريات
/// A sub item (barcode) — mandatory on purchase lines.
class PurchaseSubItemOption {
  const PurchaseSubItemOption({
    required this.sanfDno,
    required this.name,
    required this.len,
    required this.wid,
    required this.barcode,
    required this.colorNo,
  });

  factory PurchaseSubItemOption.fromJson(Map<String, dynamic> json) =>
      PurchaseSubItemOption(
        sanfDno: purchaseInt(json, 'sanf_dno') ?? 0,
        name: purchaseText(json, 'name') ?? '',
        len: purchaseDouble(json, 'len') ?? 0,
        wid: purchaseDouble(json, 'wid') ?? 0,
        barcode: purchasePlainText(json, 'barcode'),
        colorNo: purchaseInt(json, 'color_no') ?? 0,
      );

  final int sanfDno;
  final String name;
  final double len;
  final double wid;
  final String? barcode;
  final int colorNo;

  String get sizeLabel => len > 0 || wid > 0 ? '$len × $wid' : '';
}

/// سطر مسودة في نموذج الفاتورة أو المردود
/// A draft line in the invoice or return form.
class PurchaseDraftLine {
  PurchaseDraftLine({
    this.seq,
    required this.sanfNo,
    required this.sanfName,
    required this.sanfDno,
    required this.subName,
    required this.cap,
    this.qty = 1,
    this.price = 0,
    this.discountRate = 0,
    this.category,
    this.catNo = 0,
    this.styleNo = 0,
    this.colorNo = 0,
    this.seqSales,
    this.maxQty,
    this.available,
  });

  /// `SEQ` القائم في القاعدة — يُحفظ في التعديل كي لا ينقطع رابط المردودات
  /// The stored SEQ — preserved on update so return links never break.
  final int? seq;

  final int sanfNo;
  final String sanfName;
  final int sanfDno;
  final String subName;
  final double cap;
  double qty;
  double price;
  double discountRate;
  final String? category;
  final int catNo;
  final int styleNo;
  final int colorNo;

  /// رابط سطر الفاتورة الأصلي في مردود
  /// The source invoice line link on a return.
  final int? seqSales;

  /// سقف الكمية (المتبقي في المردود) — null يعني بلا سقف
  /// The quantity ceiling (remaining on a return); null means uncapped.
  final double? maxQty;

  /// المتاح في المخزن — null للمخازن المستثناة
  /// On hand in the store — null for excluded stores.
  final double? available;

  double get total => _round(qty * price);
  double get discount => _round(total * discountRate / 100);
  double get net => _round(total - discount);
  double get pcs => _round3(qty * cap);

  String get key => '$sanfNo|$sanfDno|$cap';

  Map<String, dynamic> toJson() => {
    if (seq != null) 'seq': seq,
    'sanf_no': sanfNo,
    'sanf_dno': sanfDno,
    'cap': cap,
    'qty': qty,
    'price': price,
    'discount_rate': discountRate,
    'category': category,
    'cat_no': catNo,
    'style_no': styleNo,
    'color_no': colorNo,
    if (seqSales != null) 'seq_sales': seqSales,
  };

  static double _round(double v) => (v * 100).roundToDouble() / 100;
  static double _round3(double v) => (v * 1000).roundToDouble() / 1000;
}

/// مجاميع مسودة تطابق حساب الخادم تماماً
/// Draft totals matching the server's arithmetic exactly.
class PurchaseDraftTotals {
  const PurchaseDraftTotals({
    required this.total,
    required this.discount,
    required this.net,
    required this.netBase,
    required this.count,
  });

  factory PurchaseDraftTotals.of(
    List<PurchaseDraftLine> lines, {
    double extraDiscount = 0,
    double rate = 1,
  }) {
    var total = 0.0;
    var lineDiscount = 0.0;

    for (final line in lines) {
      total += line.total;
      lineDiscount += line.discount;
    }

    total = (total * 100).roundToDouble() / 100;
    var discount = lineDiscount + math.max(0, extraDiscount);
    discount = (discount * 100).roundToDouble() / 100;

    if (discount > total) discount = total;

    final net = ((total - discount) * 100).roundToDouble() / 100;

    return PurchaseDraftTotals(
      total: total,
      discount: discount,
      net: net,
      netBase: (net * rate * 100).roundToDouble() / 100,
      count: lines.length,
    );
  }

  final double total;
  final double discount;
  final double net;

  /// المعادل بالريال — `NET × CUR_PRICE`
  /// The riyal equivalent — NET × CUR_PRICE.
  final double netBase;
  final int count;
}

/// حمولة إنشاء/تعديل فاتورة مشتريات
/// The create/update payload of a purchase invoice.
class PurchaseInvoicePayload {
  const PurchaseInvoicePayload({
    required this.billType,
    required this.date,
    required this.storeNo,
    required this.branchNo,
    required this.provNo,
    required this.provName,
    required this.provBill,
    required this.accNo1,
    required this.accNo,
    required this.curPrice,
    required this.discount,
    required this.details,
    required this.manualBillNo,
    required this.lines,
  });

  final int billType;
  final String date;
  final int storeNo;
  final int branchNo;
  final int? provNo;
  final String? provName;
  final String? provBill;
  final int accNo1;
  final int? accNo;
  final double? curPrice;
  final double discount;
  final String? details;
  final int? manualBillNo;
  final List<PurchaseDraftLine> lines;

  Map<String, dynamic> toJson() => {
    'bill_type': billType,
    'date': date,
    'store_no': storeNo,
    'branch_no': branchNo,
    'prov_no': provNo,
    'prov_name': provName,
    'prov_bill': provBill,
    'acc_no1': accNo1,
    'acc_no': accNo,
    if (curPrice != null) 'cur_price': curPrice,
    'discount': discount,
    'details': details,
    'manual_bill_no': manualBillNo,
    'lines': lines.map((l) => l.toJson()).toList(),
  };
}

/// حمولة إنشاء/تعديل مردود مشتريات — كل شيء يرثه من فاتورته
/// The create/update payload of a purchase return — everything inherited from its invoice.
class PurchaseReturnPayload {
  const PurchaseReturnPayload({
    required this.billNo,
    required this.billYear,
    required this.date,
    required this.discount,
    required this.details,
    required this.lines,
  });

  final int billNo;
  final int billYear;
  final String date;
  final double discount;
  final String? details;
  final List<PurchaseDraftLine> lines;

  Map<String, dynamic> toJson() => {
    'bill_no': billNo,
    'bill_year': billYear,
    'date': date,
    'discount': discount,
    'details': details,
    'lines': lines.map((l) => l.toJson()).toList(),
  };
}
