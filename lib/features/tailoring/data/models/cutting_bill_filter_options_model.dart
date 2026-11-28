/// خيارات فلترة قائمة الفواتير (facets) كما يجمعها الخادم من القاعدة
/// The bill-list filter options (facets) as the server aggregates them from the database.
///
/// القيم مميزة وحقيقية: أنواع الفواتير أكواد رقمية بلا قاموس أسماء في القاعدة،
/// وتُعرض أسماؤها من خريطة العميل المشتركة `cuttingBillKindName` (عادية/موقفة/ملغية/معلقة)،
/// والسنوات والفروع أرقام كما هي. القوائم المنسدلة تُملأ من هنا لا من تخمين العميل.
/// The values are distinct and real: bill kinds are numeric codes with no name dictionary
/// in the database, displayed through the shared client map `cuttingBillKindName`
/// (normal/stopped/cancelled/pending), and years/branches are numbers as stored.
/// Dropdowns are filled from here, never from client guesses.
class CuttingBillFilterOptions {
  /// أنواع الفواتير المميزة (BILLS_KINDS) مرتبة تصاعدياً
  /// The distinct bill kinds (BILLS_KINDS), ascending.
  final List<int> billKinds;

  /// السنوات المميزة مرتبة تنازلياً (الأحدث أولاً)
  /// The distinct years, descending (newest first).
  final List<int> years;

  /// الفروع المميزة مرتبة تصاعدياً / the distinct branches, ascending
  final List<int> branches;

  const CuttingBillFilterOptions({
    this.billKinds = const [],
    this.years = const [],
    this.branches = const [],
  });

  /// خيارات فارغة تُستخدم قبل وصول البيانات — القوائم تعرض «الكل» فقط
  /// Empty options used before data arrives — the pickers show "all" only.
  static const CuttingBillFilterOptions empty = CuttingBillFilterOptions();

  factory CuttingBillFilterOptions.fromJson(Map<String, dynamic> json) {
    return CuttingBillFilterOptions(
      billKinds: _ints(json['bill_kinds'] ?? json['BILL_KINDS']),
      years: _ints(json['years'] ?? json['YEARS']),
      branches: _ints(json['branches'] ?? json['BRANCHS'] ?? json['BRANCHES']),
    );
  }

  /// قائمة أرقام من قيم قد تصل نصوصاً من أوراكل — الشاذ يُسقط بصمت
  /// A list of ints from values Oracle may send as strings — odd entries drop silently.
  static List<int> _ints(dynamic raw) {
    if (raw is! List) return const [];
    final result = <int>[];

    for (final value in raw) {
      if (value == null) continue;
      final parsed =
          value is int
              ? value
              : value is double
              ? value.toInt()
              : int.tryParse(value.toString().trim());
      if (parsed != null) result.add(parsed);
    }

    return result;
  }
}

/// حالة التسليم في الفلتر — القيم مفاتيح الخادم نفسها
/// The delivery state in the filter — the values are the server keys themselves.
enum CuttingDeliveryFilter {
  pending('pending', 'قيد التنفيذ'),
  delivered('delivered', 'مُسلَّمة');

  const CuttingDeliveryFilter(this.key, this.label);

  /// مفتاح الخادم / the server key
  final String key;

  /// التسمية العربية / the Arabic label
  final String label;

  static CuttingDeliveryFilter? fromKey(String? key) => switch (key) {
    'pending' => CuttingDeliveryFilter.pending,
    'delivered' => CuttingDeliveryFilter.delivered,
    _ => null,
  };
}

/// حقل فرز القائمة — المفاتيح هي القائمة البيضاء على الخادم حرفياً
/// A list sort field — the keys are literally the server's whitelist.
enum CuttingBillSortField {
  date('date', 'التاريخ'),
  billNo('bill_no', 'رقم الفاتورة'),
  manualNo('manual_no', 'الرقم اليدوي'),
  year('year', 'السنة'),
  customer('customer', 'اسم العميل'),
  total('total', 'الإجمالي'),
  net('net', 'الصافي'),
  models('models', 'عدد الموديلات'),
  pieces('pieces', 'عدد القطع'),
  stage('stage', 'مرحلة التنفيذ');

  const CuttingBillSortField(this.key, this.label);

  /// مفتاح الخادم / the server key
  final String key;

  /// التسمية العربية / the Arabic label
  final String label;

  static CuttingBillSortField fromKey(String? key) => CuttingBillSortField
      .values
      .firstWhere((f) => f.key == key, orElse: () => CuttingBillSortField.date);
}
