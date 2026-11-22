import 'sales_parse.dart';

/// نوع استلام الفاتورة النقدية من رقم الحساب المدين:
/// 121xxxxx صندوق نقدي · 122xxxxx حساب بنكي (حوالة).
/// The cash-receipt kind from the debit account number:
/// 121xxxxx cash box · 122xxxxx bank account (transfer).
String salesPaymentKind({int? accNo, String? accName, String? method}) {
  final number = accNo ?? 0;

  if (number >= 12200000 && number <= 12299999) return 'حوالة';
  if (number >= 12100000 && number <= 12199999) return 'صندوق';

  final account = accName?.trim() ?? '';
  if (account.contains('بنك') ||
      account.contains('حوالة') ||
      account.contains('تحويل')) {
    return 'حوالة';
  }
  if (account.contains('صندوق') || account.contains('نقد')) return 'صندوق';

  final stored = method?.trim() ?? '';
  if (stored.contains('حوالة') ||
      stored.contains('تحويل') ||
      stored.contains('بنك')) {
    return 'حوالة';
  }
  if (stored.contains('صندوق') || stored.contains('نقد')) return 'صندوق';

  return stored.isNotEmpty ? stored : 'صندوق';
}

/// حالة سداد فاتورة المبيعات — تصل من الخادم مشتقّة من AMOUNT_PAID مقابل NET.
/// The sales-invoice payment state — derived server-side from AMOUNT_PAID against NET.
enum SalesPaymentStatus {
  paid('paid', 'مدفوعة'),
  partial('partial', 'جزئية'),
  unpaid('unpaid', 'غير مدفوعة');

  const SalesPaymentStatus(this.key, this.label);

  /// المفتاح المتفق عليه مع الخادم / the key agreed with the server
  final String key;

  /// التسمية العربية للعرض / the Arabic display label
  final String label;

  static SalesPaymentStatus? fromKey(String? key) => switch (key) {
    'paid' => SalesPaymentStatus.paid,
    'partial' => SalesPaymentStatus.partial,
    'unpaid' => SalesPaymentStatus.unpaid,
    _ => null,
  };

  /// لون الحالة — من لوحة ألوان التطبيق، بلا قيم ثابتة في الواجهة.
  /// The status accent as a semantic token name; the UI maps it to AppColors.
  String get tone => switch (this) {
    SalesPaymentStatus.paid => 'success',
    SalesPaymentStatus.partial => 'warning',
    SalesPaymentStatus.unpaid => 'error',
  };
}

/// هوية الفاتورة المركّبة (رقم، سنة) — مفتاح كل مزود وتنقل.
/// The composite invoice identity — the key of every provider and navigation.
class SalesBillKey {
  final int billNo;
  final int year;

  const SalesBillKey({required this.billNo, required this.year});

  /// «12345/2026» — نفس شكل `entity_id` على الخادم
  /// The same shape the server builds into `entity_id`.
  String get id => '$billNo/$year';

  @override
  bool operator ==(Object other) =>
      other is SalesBillKey && other.billNo == billNo && other.year == year;

  @override
  int get hashCode => Object.hash(billNo, year);

  @override
  String toString() => id;
}

/// صف واحد في قائمة فواتير المبيعات / one row in the sales-invoice list.
class SalesInvoiceSummary {
  final int billNo;
  final int year;
  final int? manualBillNo;
  final int? billType;

  /// التاريخ نص جاهز (YYYY-MM-DD) كما أرسله الخادم / the date string from the server.
  final String? date;

  /// التاريخ الخام للمقارنة والتصفية / the raw date for comparison.
  final DateTime? rawDate;
  final int? custNo;
  final String custName;
  final double? total;
  final double? discount;

  /// الصافي (NET) — إجمالي الفاتورة بعد الخصم، لا الرصيد المتبقي.
  /// NET is the bill's gross after discount — never the outstanding balance.
  final double? net;
  final double? amountPaid;
  final double? remaining;
  final SalesPaymentStatus? paymentStatus;

  /// نوع السداد (حقل نص حر: «1-تحويل داخلي» …) / the payment method free text.
  final String? paymentMethod;
  final int? itemsCount;
  final int? branchNo;
  final int? storeNo;
  final int? handingDone;

  /// الحساب المدين (صندوق/بنك) — يحدد «صندوق» أو «حوالة» في النقدي.
  /// The debit account (cash box/bank) — decides «صندوق» or «حوالة» for cash bills.
  final int? accNo;

  const SalesInvoiceSummary({
    required this.billNo,
    required this.year,
    this.manualBillNo,
    this.billType,
    this.date,
    this.rawDate,
    this.custNo,
    this.custName = '',
    this.total,
    this.discount,
    this.net,
    this.amountPaid,
    this.remaining,
    this.paymentStatus,
    this.paymentMethod,
    this.itemsCount,
    this.branchNo,
    this.storeNo,
    this.handingDone,
    this.accNo,
  });

  factory SalesInvoiceSummary.fromJson(Map<String, dynamic> json) {
    return SalesInvoiceSummary(
      billNo: salesInt(json, 'bill_no') ?? 0,
      year: salesInt(json, 'year') ?? 0,
      manualBillNo: salesInt(json, 'manual_bill_no'),
      billType: salesInt(json, 'bill_type'),
      date: salesPlainText(json, 'date'),
      rawDate: salesDate(json, 'date'),
      custNo: salesInt(json, 'cust_no'),
      custName: salesText(json, 'cust_name') ?? '',
      total: salesDouble(json, 'total'),
      discount: salesDouble(json, 'discount'),
      net: salesDouble(json, 'net'),
      amountPaid: salesDouble(json, 'amount_paid'),
      remaining: salesDouble(json, 'remaining'),
      paymentStatus: SalesPaymentStatus.fromKey(
        salesPlainText(json, 'payment_status'),
      ),
      paymentMethod: salesText(json, 'payment_method'),
      itemsCount: salesInt(json, 'items_count'),
      branchNo: salesInt(json, 'branch_no'),
      storeNo: salesInt(json, 'store_no'),
      handingDone: salesInt(json, 'handing_done'),
      accNo: salesInt(json, 'acc_no'),
    );
  }

  SalesBillKey get key => SalesBillKey(billNo: billNo, year: year);

  /// «12345 / 2026» — الشكل المستخدم في كل الشاشات والتقارير
  /// The shape used across every screen and report.
  String get referenceLabel => '$billNo / $year';

  /// الرقم المميز في عنوان البطاقة/الفاتورة: الرقم اليدوي أولاً.
  /// The distinctive number shown as the card/invoice title: manual first.
  String get titleLabel => '${manualBillNo ?? billNo} / $year';

  /// النص المعروض في سطر الطرف: طريقة الدفع في النقدي، واسم العميل في الآجل.
  /// The party line: the payment method for cash, the customer name for credit.
  String get partyLabel {
    if (billType == 1) {
      return salesPaymentKind(accNo: accNo, method: paymentMethod);
    }
    return custName.isEmpty ? 'عميل غير مسمّى' : custName;
  }

  String get manualLabel => manualBillNo == null ? '—' : '$manualBillNo';

  bool get isDelivered => (handingDone ?? 0) != 0;

  String get netLabel => salesNumber(net);

  String get remainingLabel => salesNumber(remaining);

  /// «الإجمالي» — TOTAL الخام من الخادم قبل الخصم.
  /// The gross TOTAL straight from the server, before any discount.
  String get totalLabel => salesNumber(total);

  /// نوع الفاتورة بلغة المُدخل: «نقدية» للنوع 1 و«آجلة» للنوع 2.
  /// The bill type in the clerk's vocabulary: 'نقدية' for 1, 'آجلة' for 2.
  String? get billTypeLabel => switch (billType) {
    1 => 'نقدية',
    2 => 'آجلة',
    _ => null,
  };
}

/// صفحة من قائمة الفواتير: الصفوف مع بيانات التصفح.
/// One page of the invoice list: the rows plus paging metadata.
class SalesInvoicePage {
  final List<SalesInvoiceSummary> items;
  final int total;
  final int page;
  final int pages;
  final int limit;

  const SalesInvoicePage({
    this.items = const [],
    this.total = 0,
    this.page = 1,
    this.pages = 0,
    this.limit = 20,
  });

  bool get hasMore => page < pages;
}
