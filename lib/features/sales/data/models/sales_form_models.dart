import 'sales_parse.dart';

/// نماذج المرحلة ب: مراجع النموذجين، بحث الأصناف/العملاء، سطور المسودة، وحمولة الكتابة.
/// Phase B models: the two forms' references, item/customer lookups, draft lines, and the
/// write payload.
///
/// ── قاعدة مثبتة: المجاميع تُحسب من السطور هنا للعرض فقط، والخادم يعيد حسابها؛ لا يُرسل
///    أي مبلغ محسوب من العميل كقيمة نهائية.
/// ── Pinned rule: totals are computed here for display only; the server recomputes them and
///    never trusts a client-computed amount.

/// نوع فاتورة معروض في النموذج (نقدي 1 / آجل 2). / a bill type shown in the form.
class SalesBillTypeOption {
  final int value;
  final String label;

  const SalesBillTypeOption({required this.value, required this.label});

  factory SalesBillTypeOption.fromJson(Map<String, dynamic> json) {
    return SalesBillTypeOption(
      value: salesInt(json, 'value') ?? 1,
      label: salesText(json, 'label') ?? '',
    );
  }
}

/// مخزن من مراجع المخازن (رقمه وحسابه المخزني). / a store from the reference payload.
class SalesStoreOption {
  final int storeNo;
  final String? storeName;
  final int? invAccNo;

  const SalesStoreOption({
    required this.storeNo,
    this.storeName,
    this.invAccNo,
  });

  factory SalesStoreOption.fromJson(Map<String, dynamic> json) {
    return SalesStoreOption(
      storeNo: salesInt(json, 'store_no') ?? 0,
      storeName: salesText(json, 'store_name'),
      invAccNo: salesInt(json, 'inv_acc_no'),
    );
  }

  String get label => storeName ?? 'مخزن $storeNo';
}

/// عملة معروضة في النموذج. / a currency from the reference payload.
class SalesCurrencyOption {
  final int curNo;
  final String? curName;

  const SalesCurrencyOption({required this.curNo, this.curName});

  factory SalesCurrencyOption.fromJson(Map<String, dynamic> json) {
    return SalesCurrencyOption(
      curNo: salesInt(json, 'cur_no') ?? 0,
      curName: salesText(json, 'cur_name'),
    );
  }

  String get label => curName ?? 'عملة $curNo';
}

/// فرع معروض في النموذج. / a branch from the reference payload.
class SalesBranchOption {
  final int branchNo;
  final String? nameAr;
  final String? nameEn;

  const SalesBranchOption({
    required this.branchNo,
    this.nameAr,
    this.nameEn,
  });

  factory SalesBranchOption.fromJson(Map<String, dynamic> json) {
    return SalesBranchOption(
      branchNo: salesInt(json, 'branch_no') ?? 0,
      nameAr: salesText(json, 'branch_name_ar'),
      nameEn: salesText(json, 'branch_name_en'),
    );
  }

  String get label => nameAr ?? nameEn ?? 'فرع $branchNo';
}

/// حمولة مراجع النموذجين كما يرسلها `GET /sales/reference`.
/// The reference payload served by `GET /sales/reference`.
class SalesReference {
  final List<SalesBillTypeOption> billTypes;
  final Map<int, int> revenueAccounts;
  final Map<int, int> returnAccounts;
  final int maxLines;
  final List<SalesStoreOption> stores;
  final List<SalesCurrencyOption> currencies;
  final List<SalesBranchOption> branches;

  const SalesReference({
    this.billTypes = const [],
    this.revenueAccounts = const {},
    this.returnAccounts = const {},
    this.maxLines = 200,
    this.stores = const [],
    this.currencies = const [],
    this.branches = const [],
  });

  factory SalesReference.fromJson(Map<String, dynamic> json) {
    List<T> list<T>(String key, T Function(Map<String, dynamic>) reader) {
      final raw = salesField(json, key);
      if (raw is! List) return <T>[];
      return raw
          .whereType<Map>()
          .map((e) => reader(Map<String, dynamic>.from(e)))
          .toList();
    }

    Map<int, int> accounts(String key) {
      final raw = salesField(json, key);
      if (raw is! Map) return const {};
      final out = <int, int>{};
      raw.forEach((k, v) {
        final code = int.tryParse(k.toString());
        final account = v is int ? v : int.tryParse(v.toString());
        if (code != null && account != null) out[code] = account;
      });
      return out;
    }

    return SalesReference(
      billTypes: list('bill_types', SalesBillTypeOption.fromJson),
      revenueAccounts: accounts('revenue_accounts'),
      returnAccounts: accounts('return_accounts'),
      maxLines: salesInt(json, 'max_lines') ?? 200,
      stores: list('stores', SalesStoreOption.fromJson),
      currencies: list('currencies', SalesCurrencyOption.fromJson),
      branches: list('branches', SalesBranchOption.fromJson),
    );
  }

  int revenueAccountFor(int billType) => revenueAccounts[billType] ?? 0;

  int returnAccountFor(int billType) => returnAccounts[billType] ?? 0;

  String labelFor(int billType) => billTypes
      .where((t) => t.value == billType)
      .map((t) => t.label)
      .fold<String?>(null, (a, b) => a ?? b) ??
      (billType == 1 ? 'نقدي' : 'آجل');
}

/// صنف من بحث النموذج — الاسم والتكلفة والسعر الافتراضي وسعة الكرتون.
/// An item from the form lookup — name, cost, default price and carton capacity.
class SalesItemOption {
  final int sanfNo;
  final String? sanfName;
  final double? cap;
  final double? cost;
  final double? price;
  final int? catNo;
  final int? styleNo;
  final String? category;

  const SalesItemOption({
    required this.sanfNo,
    this.sanfName,
    this.cap,
    this.cost,
    this.price,
    this.catNo,
    this.styleNo,
    this.category,
  });

  factory SalesItemOption.fromJson(Map<String, dynamic> json) {
    return SalesItemOption(
      sanfNo: salesInt(json, 'sanf_no') ?? 0,
      sanfName: salesText(json, 'sanf_name'),
      cap: salesDouble(json, 'cap'),
      cost: salesDouble(json, 'cost'),
      price: salesDouble(json, 'price'),
      catNo: salesInt(json, 'cat_no'),
      styleNo: salesInt(json, 'style_no'),
      category: salesText(json, 'category'),
    );
  }

  String get label => sanfName ?? 'صنف $sanfNo';
}

/// عميل من بحث النموذج — رقم الحساب لازم للفاتورة الآجلة.
/// A customer from the form lookup — the ledger account is required on credit bills.
class SalesCustomerOption {
  final int custNo;
  final String? custName;
  final int? accNo;
  final String? telNo1;
  final String? address;

  const SalesCustomerOption({
    required this.custNo,
    this.custName,
    this.accNo,
    this.telNo1,
    this.address,
  });

  factory SalesCustomerOption.fromJson(Map<String, dynamic> json) {
    return SalesCustomerOption(
      custNo: salesInt(json, 'cust_no') ?? 0,
      custName: salesText(json, 'cust_name'),
      accNo: salesInt(json, 'acc_no'),
      telNo1: salesPlainText(json, 'tel_no1'),
      address: salesText(json, 'address'),
    );
  }

  String get label => custName ?? 'عميل $custNo';
}

/// سطر مسودة داخل النموذج — المجاميع تُحسب من الكمية والسعر ونسبة الخصم.
/// A draft line inside the form — totals derive from quantity, price and discount rate.
class SalesDraftLine {
  final int sanfNo;
  final String name;
  final double qty;
  final double price;
  final double discountRate;
  final double cap;
  final double cost;
  final int? seqSales;
  final String? remarks;

  const SalesDraftLine({
    required this.sanfNo,
    required this.name,
    this.qty = 1,
    this.price = 0,
    this.discountRate = 0,
    this.cap = 1,
    this.cost = 0,
    this.seqSales,
    this.remarks,
  });

  factory SalesDraftLine.fromItem(SalesItemOption item, {double? qty}) {
    return SalesDraftLine(
      sanfNo: item.sanfNo,
      name: item.label,
      qty: qty ?? 1,
      price: item.price ?? 0,
      cap: (item.cap ?? 0) > 0 ? item.cap! : 1,
      cost: item.cost ?? 0,
    );
  }

  /// سطر من تفاصيل فاتورة قائمة عند التعديل.
  /// A line rebuilt from an existing invoice while editing.
  factory SalesDraftLine.fromInvoiceLine({
    required int sanfNo,
    required String name,
    double? qty,
    double? price,
    double? discountRate,
    double? cap,
    String? remarks,
  }) {
    return SalesDraftLine(
      sanfNo: sanfNo,
      name: name,
      qty: qty ?? 1,
      price: price ?? 0,
      discountRate: discountRate ?? 0,
      cap: (cap ?? 0) > 0 ? cap! : 1,
      remarks: remarks,
    );
  }

  double get gross => _round(qty * price);

  double get discount => _round(gross * discountRate / 100);

  double get net => _round(gross - discount);

  SalesDraftLine copyWith({
    String? name,
    double? qty,
    double? price,
    double? discountRate,
    double? cap,
    double? cost,
    String? remarks,
  }) {
    return SalesDraftLine(
      sanfNo: sanfNo,
      name: name ?? this.name,
      qty: qty ?? this.qty,
      price: price ?? this.price,
      discountRate: discountRate ?? this.discountRate,
      cap: cap ?? this.cap,
      cost: cost ?? this.cost,
      seqSales: seqSales,
      remarks: remarks ?? this.remarks,
    );
  }

  Map<String, dynamic> toJson() => {
        'sanf_no': sanfNo,
        'qty': qty,
        'price': price,
        if (discountRate > 0) 'discount_rate': discountRate,
        if (cap > 0) 'cap': cap,
        if (cost > 0) 'cost': cost,
        if (seqSales != null) 'seq_sales': seqSales,
        if (remarks != null && remarks!.trim().isNotEmpty)
          'remarks': remarks!.trim(),
      };

  static double _round(double v) => double.parse(v.toStringAsFixed(2));
}

/// مجاميع مسودة المستند — للعرض وللاتساق قبل الإرسال.
/// The draft document totals — for display and pre-submit consistency.
class SalesDraftTotals {
  final double total;
  final double discount;
  final double net;
  final int count;

  const SalesDraftTotals({
    this.total = 0,
    this.discount = 0,
    this.net = 0,
    this.count = 0,
  });

  factory SalesDraftTotals.of(List<SalesDraftLine> lines, {double extra = 0}) {
    var total = 0.0;
    var discount = 0.0;

    for (final line in lines) {
      total += line.gross;
      discount += line.discount;
    }

    discount += extra < 0 ? 0 : extra;
    if (discount > total) discount = total;

    return SalesDraftTotals(
      total: double.parse(total.toStringAsFixed(2)),
      discount: double.parse(discount.toStringAsFixed(2)),
      net: double.parse((total - discount).toStringAsFixed(2)),
      count: lines.length,
    );
  }

  String get totalLabel => salesNumber(total);

  String get discountLabel => salesNumber(discount);

  String get netLabel => salesNumber(net);
}

/// حمولة الكتابة المرسلة إلى `POST /sales/invoices` و`POST /sales/returns`.
/// The write payload sent to `POST /sales/invoices` and `POST /sales/returns`.
class SalesWritePayload {
  final int billType;
  final DateTime date;
  final int storeNo;
  final int? branchNo;
  final int? custNo;
  final String? custName;
  final String? telNo1;
  final String? address;
  final int? accNo;
  final int? accNo1;
  final int? curNo;
  final double? curPrice;
  final double? discount;
  final double? amountPaid;
  final String? paymentMethod;
  final String? note;
  final int? billNo;
  final int? billYear;
  final List<SalesDraftLine> lines;

  const SalesWritePayload({
    required this.billType,
    required this.date,
    required this.storeNo,
    this.branchNo,
    this.custNo,
    this.custName,
    this.telNo1,
    this.address,
    this.accNo,
    this.accNo1,
    this.curNo,
    this.curPrice,
    this.discount,
    this.amountPaid,
    this.paymentMethod,
    this.note,
    this.billNo,
    this.billYear,
    this.lines = const [],
  });

  Map<String, dynamic> toJson() => {
        'bill_type': billType,
        'date': isoDate(date),
        'store_no': storeNo,
        if (branchNo != null && branchNo! > 0) 'branch_no': branchNo,
        if (custNo != null && custNo! > 0) 'cust_no': custNo,
        if (custName != null && custName!.trim().isNotEmpty)
          'cust_name': custName!.trim(),
        if (telNo1 != null && telNo1!.trim().isNotEmpty) 'tel_no1': telNo1!.trim(),
        if (address != null && address!.trim().isNotEmpty)
          'address': address!.trim(),
        if (accNo != null && accNo! > 0) 'acc_no': accNo,
        if (accNo1 != null && accNo1! > 0) 'acc_no1': accNo1,
        if (curNo != null && curNo! > 0) 'cur_no': curNo,
        if (curPrice != null && curPrice! > 0) 'cur_price': curPrice,
        if (discount != null && discount! > 0) 'discount': discount,
        if (amountPaid != null && amountPaid! > 0) 'amount_paid': amountPaid,
        if (paymentMethod != null && paymentMethod!.trim().isNotEmpty)
          'payment_method': paymentMethod!.trim(),
        if (note != null && note!.trim().isNotEmpty) 'note': note!.trim(),
        if (billNo != null && billNo! > 0) 'bill_no': billNo,
        if (billYear != null && billYear! > 0) 'bill_year': billYear,
        'lines': lines.map((l) => l.toJson()).toList(),
      };

  static String isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

/// نتيجة الكتابة: الهوية المركّبة ورقم القيد المرحَّل.
/// The write result: the composite identity plus the posted entry number.
class SalesWriteResult {
  final int number;
  final int year;
  final int? manualNo;
  final int? entryNo;

  const SalesWriteResult({
    required this.number,
    required this.year,
    this.manualNo,
    this.entryNo,
  });

  factory SalesWriteResult.fromJson(Map<String, dynamic> json) {
    return SalesWriteResult(
      number: salesInt(json, 'bill_no') ?? salesInt(json, 'return_no') ?? 0,
      year: salesInt(json, 'year') ?? 0,
      manualNo:
          salesInt(json, 'manual_bill_no') ?? salesInt(json, 'manual_return_no'),
      entryNo: salesInt(json, 'entry_no'),
    );
  }
}
