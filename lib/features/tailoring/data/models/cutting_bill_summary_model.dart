import 'tailoring_edit_models.dart';
import 'tailoring_parse.dart';

/// حالة دفع الفاتورة في القائمة — تصل من الخادم فقط لمن يملك صلاحية الدفع،
/// وغيابها يعني «محجوبة» لا «غير مدفوعة».
/// The bill payment state in the list — it arrives from the server only for payment-grant
/// holders; its absence means "withheld", never "unpaid".
enum CuttingPaymentStatus {
  paid('paid', 'مدفوعة'),
  partial('partial', 'جزئية'),
  unpaid('unpaid', 'غير مدفوعة');

  const CuttingPaymentStatus(this.key, this.label);

  /// المفتاح المتفق عليه مع الخادم / the key agreed with the server
  final String key;

  /// التسمية العربية للعرض / the Arabic display label
  final String label;

  /// قراءة آمنة لمفتاح الخادم — أي قيمة غريبة تصبح `null`
  /// A safe read of the server key — any odd value becomes `null`.
  static CuttingPaymentStatus? fromKey(String? key) => switch (key) {
    'paid' => CuttingPaymentStatus.paid,
    'partial' => CuttingPaymentStatus.partial,
    'unpaid' => CuttingPaymentStatus.unpaid,
    _ => null,
  };
}

/// اسم نوع الفاتورة كما يعرفه النظام القديم: 1 عادية، 2 موقفة، 3 ملغية، 4 معلقة.
/// الخريطة على العميل لأن القاعدة تخزن الكود الرقمي (BILLS_KINDS) بلا قاموس أسماء،
/// وهي المصدر الوحيد للتسمية في البطاقة ولوحة الفلترة والشرائح النشطة معاً.
/// The bill-kind name as the legacy system knows it: 1 normal, 2 stopped, 3 cancelled,
/// 4 pending. The map lives on the client because the database stores the numeric code
/// (BILLS_KINDS) with no name dictionary — the single naming source for the header card,
/// the filter sheet and the active chips alike.
String? cuttingBillKindName(int? kind) => switch (kind) {
  1 => 'عادية',
  2 => 'موقفة',
  3 => 'ملغية',
  4 => 'معلقة',
  _ => null,
};

/// صف واحد في قائمة فواتير التفصيل
/// One row in the cutting-bill list.
///
/// هوية الفاتورة مركّبة (الرقم، السنة) لأن `BILL_NO` وحده يتكرر بين السنوات؛ لذا
/// [CuttingBillKey] هو مفتاح التنقل والمزودات لا الرقم وحده.
/// The bill identity is the composite (number, year) because `BILL_NO` repeats across
/// years; hence [CuttingBillKey] — not the bare number — is the navigation and provider key.
class CuttingBillSummary {
  final int billNo;
  final int year;

  /// الرقم اليدوي المطبوع على الكرت / the manual number printed on the card
  final int? manualBillNo;

  /// التاريخ الجاهز للعرض (يوم/شهر/سنة)
  /// The display date (DD/MM/YYYY).
  final String? date;

  /// التاريخ الخام ISO للفلترة والمقارنة
  /// The raw ISO date for filtering and comparison.
  final DateTime? rawDate;

  final int? custNo;
  final String custName;
  final String? telNo1;

  final int modelsCount;
  final int piecesCount;

  final double? total;
  final double? discount;
  final double? net;

  final int? handingDone;
  final int ordsdid;

  /// نوع الفاتورة: كود رقمي كما في القاعدة بلا قاموس أسماء
  /// The bill kind: a numeric code as stored, with no name dictionary.
  final int? billKind;

  /// هل الفاتورة مستعجلة؟ — علم URGENT من صف الفاتورة
  /// Is the bill urgent? — the URGENT flag from the bill row.
  final bool urgent;

  /// رقم الفرع من صف الفاتورة / the branch number from the bill row
  final int? branchNo;

  /// المدفوع (العربون) — يصل فقط مع صلاحية `tailoring.payments_view`
  /// The paid deposit — arrives only with the `tailoring.payments_view` grant.
  final double? paid;

  /// المتبقي = الإجمالي − المدفوع — نفس قرار شاشة الدفع
  /// Remaining = total − paid — the same rule as the payment screen.
  final double? remaining;

  /// حالة الدفع المحسوبة على الخادم — `null` حين تُحجب خانات المال
  /// The server-computed payment state — `null` when money fields are withheld.
  final CuttingPaymentStatus? paymentStatus;

  /// قدرة التعديل التي يقررها الخادم — تظهر فقط في منتقي التعديل.
  /// Server-decided edit capability — shown only in the edit picker.
  final TailoringEditMode? editMode;
  final bool financialEditable;
  final List<String> editReasons;

  const CuttingBillSummary({
    required this.billNo,
    required this.year,
    this.manualBillNo,
    this.date,
    this.rawDate,
    this.custNo,
    this.custName = '',
    this.telNo1,
    this.modelsCount = 0,
    this.piecesCount = 0,
    this.total,
    this.discount,
    this.net,
    this.handingDone,
    this.ordsdid = 0,
    this.billKind,
    this.urgent = false,
    this.branchNo,
    this.paid,
    this.remaining,
    this.paymentStatus,
    this.editMode,
    this.financialEditable = false,
    this.editReasons = const [],
  });

  factory CuttingBillSummary.fromJson(Map<String, dynamic> json) {
    return CuttingBillSummary(
      billNo: tailoringInt(json, 'bill_no') ?? 0,
      year: tailoringInt(json, 'year') ?? 0,
      manualBillNo: tailoringInt(json, 'manual_bill_no'),
      date: tailoringDisplayDate(json, 'date', rawKey: 'raw_date'),
      rawDate: tailoringDate(json, 'raw_date'),
      custNo: tailoringInt(json, 'cust_no'),
      custName: tailoringText(json, 'cust_name') ?? '',
      telNo1: tailoringPlainText(json, 'tel_no1'),
      modelsCount: tailoringInt(json, 'models_count') ?? 0,
      piecesCount: tailoringInt(json, 'pieces_count') ?? 0,
      total: tailoringDouble(json, 'total'),
      discount: tailoringDouble(json, 'discount'),
      net: tailoringDouble(json, 'net'),
      handingDone: tailoringInt(json, 'handing_done'),
      ordsdid: tailoringInt(json, 'ordsdid') ?? 0,
      billKind: tailoringInt(json, 'bill_kind'),
      urgent: (tailoringInt(json, 'urgent') ?? 0) != 0,
      branchNo: tailoringInt(json, 'branch_no'),
      paid: tailoringDouble(json, 'paid'),
      remaining: tailoringDouble(json, 'remaining'),
      paymentStatus: CuttingPaymentStatus.fromKey(
        tailoringPlainText(json, 'payment_status'),
      ),
      editMode:
          json['capability'] is Map
              ? TailoringEditCapability.fromJson(
                Map<String, dynamic>.from(json['capability'] as Map),
              ).mode
              : null,
      financialEditable:
          json['capability'] is Map &&
          TailoringEditCapability.fromJson(
            Map<String, dynamic>.from(json['capability'] as Map),
          ).financialEditable,
      editReasons:
          json['capability'] is Map
              ? TailoringEditCapability.fromJson(
                Map<String, dynamic>.from(json['capability'] as Map),
              ).reasons
              : const [],
    );
  }

  /// مفتاح الهوية المركّبة / the composite identity key
  CuttingBillKey get key => CuttingBillKey(billNo: billNo, year: year);

  /// هل تم تسليم الفاتورة بالكامل؟
  /// Is the bill fully delivered?
  bool get isDelivered => (handingDone ?? 0) != 0;

  /// «12345 / 2026» — الشكل المستخدم في كل الشاشات والتقارير
  /// "12345 / 2026" — the shape used across every screen and report.
  String get referenceLabel => '$billNo / $year';

  /// الرقم اليدوي أو شرطة عند غيابه
  /// The manual number, or a dash when absent.
  String get manualLabel => manualBillNo == null ? '—' : '$manualBillNo';

  /// الصافي منسّقاً / the net total, formatted
  String get netLabel => tailoringNumber(net);
}

/// هوية الفاتورة المركّبة — مفتاح كل مزود وتنقل
/// The composite bill identity — the key of every provider and navigation.
class CuttingBillKey {
  final int billNo;
  final int year;

  const CuttingBillKey({required this.billNo, required this.year});

  /// «12345/2026» — نفس الشكل الذي يبنيه الخادم في `entity_id`
  /// "12345/2026" — the same shape the server builds into `entity_id`.
  String get id => '$billNo/$year';

  @override
  bool operator ==(Object other) =>
      other is CuttingBillKey && other.billNo == billNo && other.year == year;

  @override
  int get hashCode => Object.hash(billNo, year);

  @override
  String toString() => id;
}

/// صفحة من قائمة الفواتير: الصفوف مع بيانات التصفح
/// One page of the bill list: the rows plus paging metadata.
class CuttingBillPage {
  final List<CuttingBillSummary> items;
  final int total;
  final int page;
  final int pages;
  final int limit;

  const CuttingBillPage({
    this.items = const [],
    this.total = 0,
    this.page = 1,
    this.pages = 0,
    this.limit = 50,
  });

  bool get hasMore => page < pages;
}
