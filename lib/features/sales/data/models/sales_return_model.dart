import 'sales_parse.dart';

/// سطر صنف واحد داخل مردود المبيعات (من RETURN_SALES_DETAILES + اسم الصنف).
/// One item line inside a sales return (RETURN_SALES_DETAILES joined to its SANFS name).
class SalesReturnLine {
  final int? seq;
  final int? sanfNo;
  final int? sanfDno;
  final String? sanfName;
  final String? subName;
  final double? qty;
  final double? cap;
  final double? pcs;
  final double? price;
  final double? discountRate;
  final double? discount;
  final double? bouns;
  final double? total;
  final String? category;

  const SalesReturnLine({
    this.seq,
    this.sanfNo,
    this.sanfDno,
    this.sanfName,
    this.subName,
    this.qty,
    this.cap,
    this.pcs,
    this.price,
    this.discountRate,
    this.discount,
    this.bouns,
    this.total,
    this.category,
  });

  factory SalesReturnLine.fromJson(Map<String, dynamic> json) {
    return SalesReturnLine(
      seq: salesInt(json, 'seq'),
      sanfNo: salesInt(json, 'sanf_no'),
      sanfDno: salesInt(json, 'sanf_dno'),
      sanfName: salesText(json, 'sanf_name'),
      subName: salesText(json, 'sub_name'),
      qty: salesDouble(json, 'qty'),
      cap: salesDouble(json, 'cap'),
      pcs: salesDouble(json, 'pcs'),
      price: salesDouble(json, 'price'),
      discountRate: salesDouble(json, 'discount_rate'),
      discount: salesDouble(json, 'discount'),
      bouns: salesDouble(json, 'bouns'),
      total: salesDouble(json, 'total'),
      category: salesText(json, 'category'),
    );
  }

  /// الاسم الفرعي هو ما يُطبع في سطر المردود؛ والاسم الرئيسي احتياط عند غيابه.
  /// The sub-item name is what the return line prints; the main name is the fallback.
  String get name {
    final sub = subName?.trim();
    if (sub != null && sub.isNotEmpty) return sub;
    return sanfName?.trim().isNotEmpty == true ? sanfName! : '—';
  }

  String get qtyLabel => salesNumber(qty);

  String get totalLabel => salesNumber(total);
}

/// هوية المردود المركّبة (رقم، سنة) — مفتاح كل مزود وتنقل.
/// The composite return identity — the key of every provider and navigation.
class SalesReturnKey {
  final int returnNo;
  final int year;

  const SalesReturnKey({required this.returnNo, required this.year});

  String get id => '$returnNo/$year';

  @override
  bool operator ==(Object other) =>
      other is SalesReturnKey && other.returnNo == returnNo && other.year == year;

  @override
  int get hashCode => Object.hash(returnNo, year);

  @override
  String toString() => id;
}

/// صف واحد في قائمة مردودات المبيعات / one row in the sales-returns list.
class SalesReturnSummary {
  final int returnNo;
  final int year;
  final int? manualReturnNo;

  /// الفاتورة الأصلية المرتبط بها المردود (رقم، سنة) — قد تغيب.
  /// The origin bill this return links to (number, year) — may be absent.
  final int? billNo;
  final int? billYear;
  final int? billType;
  final String? date;
  final int? custNo;
  final String custName;
  final double? total;
  final double? discount;
  final double? net;
  final int? branchNo;
  final int? storeNo;

  /// عدد سطور المردود كما يحسبه الخادم في القائمة.
  /// The return's line count, computed by the server for the list.
  final int? itemsCount;

  const SalesReturnSummary({
    required this.returnNo,
    required this.year,
    this.manualReturnNo,
    this.billNo,
    this.billYear,
    this.billType,
    this.date,
    this.custNo,
    this.custName = '',
    this.total,
    this.discount,
    this.net,
    this.branchNo,
    this.storeNo,
    this.itemsCount,
  });

  factory SalesReturnSummary.fromJson(Map<String, dynamic> json) {
    return SalesReturnSummary(
      returnNo: salesInt(json, 'return_no') ?? 0,
      year: salesInt(json, 'year') ?? 0,
      manualReturnNo: salesInt(json, 'manual_return_no'),
      billNo: salesInt(json, 'bill_no'),
      billYear: salesInt(json, 'bill_year'),
      billType: salesInt(json, 'bill_type'),
      date: salesPlainText(json, 'date'),
      custNo: salesInt(json, 'cust_no'),
      custName: salesText(json, 'cust_name') ?? '',
      total: salesDouble(json, 'total'),
      discount: salesDouble(json, 'discount'),
      net: salesDouble(json, 'net'),
      branchNo: salesInt(json, 'branch_no'),
      storeNo: salesInt(json, 'store_no'),
      itemsCount: salesInt(json, 'items_count'),
    );
  }

  SalesReturnKey get key => SalesReturnKey(returnNo: returnNo, year: year);

  String get referenceLabel => '$returnNo / $year';

  /// الرقم المميز في عنوانبطاقة المردود: الرقم اليدوي أولاً.
  /// The distinctive title of the return card: the manual number first.
  String get titleLabel => '${manualReturnNo ?? returnNo} / $year';

  String get manualLabel => manualReturnNo == null ? '—' : '$manualReturnNo';

  String get netLabel => salesNumber(net);

  /// «الإجمالي» — RETURN_TOTAL الخام من الخادم قبل الخصم.
  /// The gross RETURN_TOTAL straight from the server, before any discount.
  String get totalLabel => salesNumber(total);

  /// نوع المردود بلغة المُدخل: «نقدية» للنوع 1 و«آجلة» للنوع 2.
  /// The return type in the clerk's vocabulary: 'نقدية' for 1, 'آجلة' for 2.
  String? get billTypeLabel => switch (billType) {
    1 => 'نقدية',
    2 => 'آجلة',
    _ => null,
  };

  /// «21382 / 2026» للفاتورة الأصلية، أو شرطة عند غيابها.
  /// The origin bill's "21382 / 2026", or a dash when absent.
  String get originLabel =>
      (billNo == null || billYear == null) ? '—' : '$billNo / $billYear';
}

/// مردود مبيعات كامل: الرأس + سطور الأصناف.
/// A full sales return: the header plus its item lines.
class SalesReturnDetail {
  final int returnNo;
  final int year;
  final int? manualReturnNo;
  final int? billNo;
  final int? billYear;
  final int? billType;
  final String? date;
  final int? custNo;
  final String custName;
  final int? accNo;
  final String? accName;
  final String? note;
  final String? createdByName;
  final int? storeNo;
  final int? branchNo;
  final int? curNo;
  final String? curName;
  final int itemsCount;
  final double? total;
  final double? discount;
  final double? disRate;
  final double? net;
  final List<SalesReturnLine> lines;

  const SalesReturnDetail({
    required this.returnNo,
    required this.year,
    this.manualReturnNo,
    this.billNo,
    this.billYear,
    this.billType,
    this.date,
    this.custNo,
    this.custName = '',
    this.accNo,
    this.accName,
    this.note,
    this.createdByName,
    this.storeNo,
    this.branchNo,
    this.curNo,
    this.curName,
    this.itemsCount = 0,
    this.total,
    this.discount,
    this.disRate,
    this.net,
    this.lines = const [],
  });

  factory SalesReturnDetail.fromJson(Map<String, dynamic> json) {
    return SalesReturnDetail(
      returnNo: salesInt(json, 'return_no') ?? 0,
      year: salesInt(json, 'year') ?? 0,
      manualReturnNo: salesInt(json, 'manual_return_no'),
      billNo: salesInt(json, 'bill_no'),
      billYear: salesInt(json, 'bill_year'),
      billType: salesInt(json, 'bill_type'),
      date: salesPlainText(json, 'date'),
      custNo: salesInt(json, 'cust_no'),
      custName: salesText(json, 'cust_name') ?? '',
      accNo: salesInt(json, 'acc_no'),
      accName: salesText(json, 'acc_name'),
      note: salesText(json, 'note'),
      createdByName: salesText(json, 'created_by_name'),
      storeNo: salesInt(json, 'store_no'),
      branchNo: salesInt(json, 'branch_no'),
      curNo: salesInt(json, 'cur_no'),
      curName: salesText(json, 'cur_name'),
      itemsCount: salesInt(json, 'items_count') ?? 0,
      total: salesDouble(json, 'total'),
      discount: salesDouble(json, 'discount'),
      disRate: salesDouble(json, 'dis_rate'),
      net: salesDouble(json, 'net'),
      lines: (json['details'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => SalesReturnLine.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }

  SalesReturnKey get key => SalesReturnKey(returnNo: returnNo, year: year);

  String get referenceLabel => '$returnNo / $year';

  /// الرقم المميز في عنوان المردود: الرقم اليدوي أولاً ثم رقم النظام.
  /// The distinctive number in the return title: the manual number first, system number second.
  String get titleLabel => '${manualReturnNo ?? returnNo} / $year';

  /// الحساب المالي (المدين) للمردود / the return's financial (debit) account label.
  String get accountLabel {
    final name = accName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final account = accNo;
    if (account != null && account > 0) return '$account';
    final customer = custNo;
    return customer == null ? '—' : '$customer';
  }

  /// نوع المردود بلغة المُدخل: «نقدية» للنوع 1 و«آجلة» للنوع 2.
  /// The return type in the clerk's vocabulary: 'نقدية' for 1, 'آجلة' for 2.
  String? get billTypeLabel => switch (billType) {
    1 => 'نقدية',
    2 => 'آجلة',
    _ => null,
  };

  String get currencyLabel => curName ?? 'ر.ي';

  String get originLabel =>
      (billNo == null || billYear == null) ? '—' : '$billNo / $billYear';
}

/// صفحة من قائمة المردودات / one page of the returns list.
class SalesReturnPage {
  final List<SalesReturnSummary> items;
  final int total;
  final int page;
  final int pages;
  final int limit;

  const SalesReturnPage({
    this.items = const [],
    this.total = 0,
    this.page = 1,
    this.pages = 0,
    this.limit = 20,
  });

  bool get hasMore => page < pages;
}
