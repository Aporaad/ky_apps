import 'dart:math';

import 'package:flutter/material.dart' show TextEditingController;

import 'tailoring_parse.dart';

/// نماذج إنشاء فاتورة التفصيل: المرجع، الخيارات، المقاسات السابقة، الأقمشة، الاقتباس،
/// المسودات، وحمولة الكتابة — كلها تُقرأ بدوال [tailoring_parse] الموحدة.
/// The cutting-bill creation models: the reference, options, previous models, fabrics, the
/// quote, the drafts and the write payload — all read through the shared readers.
///
/// ── قاعدة مثبتة: المجاميع والاستهلاك المعروضة هنا للعرض فقط؛ الخادم يعيد حساب كل شيء
///    عند الحفظ ولا يأخذ قيماً محسوبة من العميل كنهائية.
/// ── Pinned rule: the totals and consumption shown here are display-only; the server
///    recomputes everything at save and never trusts a client-computed number.

// ─────────────────────────────────────────────────────────────────────────────
// المرجع / the reference
// ─────────────────────────────────────────────────────────────────────────────

/// معاينة الأرقام التالية — تقديرية لأن الزناد يركّب OHID فعلياً.
/// The next-numbers preview — an estimate because the trigger composes the real OHID.
class TailoringNextNumbers {
  final int? billNo;
  final int? manualBillNo;
  final int? year;
  final int? ohidPreview;

  /// معاينة تسلسل الموديل التالي (SALES_DETAILES_SHAPES.SEQ_NO) ليعرضها جدول الموديلات.
  /// The next model-sequence preview (SALES_DETAILES_SHAPES.SEQ_NO) for the table.
  final int? nextShapeSeq;

  const TailoringNextNumbers({
    this.billNo,
    this.manualBillNo,
    this.year,
    this.ohidPreview,
    this.nextShapeSeq,
  });

  factory TailoringNextNumbers.fromJson(Map<String, dynamic> json) {
    return TailoringNextNumbers(
      billNo: tailoringInt(json, 'bill_no'),
      manualBillNo: tailoringInt(json, 'manual_bill_no'),
      year: tailoringInt(json, 'year'),
      ohidPreview: tailoringInt(json, 'ohid_preview'),
      nextShapeSeq: tailoringInt(json, 'next_shape_seq'),
    );
  }
}

/// عائلة موديل (فئة الخياط مدمجة في التسمية: قطريA/قطريB...).
/// A model family — the tailor grade is embedded in the label (QatariA/QatariB...).
class TailoringFamilyOption {
  final int value;
  final String? label;
  final int? typeNo;

  const TailoringFamilyOption({required this.value, this.label, this.typeNo});

  factory TailoringFamilyOption.fromJson(Map<String, dynamic> json) {
    return TailoringFamilyOption(
      value: tailoringInt(json, 'value') ?? 0,
      label: tailoringText(json, 'label'),
      typeNo: tailoringInt(json, 'type_no'),
    );
  }

  String get label2 => label ?? 'موديل $value';
}

/// أنماط الأساس: كل العائلات كما يقدمها المرجع — الفئة تُركَّب فوقها بالاسم.
/// The base styles: every family as the reference serves it — the grade composes by name.
List<TailoringFamilyOption> tailoringBaseFamilies(
  TailoringCreateReference? reference,
) {
  return reference?.families ?? const [];
}

/// خيار فئة الخياط كما يعرّفه المستخدم حرفياً: (1-A / 2-B / 3-AA / 4-BB) فقط.
/// A tailor-grade option exactly as the user defines: (1-A / 2-B / 3-AA / 4-BB) only.
class TailoringGradeOption {
  final String code;
  final String label;

  const TailoringGradeOption({required this.code, required this.label});

  /// النص المعروض في القائمة / the text shown in the dropdown.
  String get display => '$code-$label';
}

/// قائمة الفئات الصحيحة الوحيدة المقبولة — بلا أي خيار آخر (طلب المستخدم الحرفي).
/// The only accepted grade list — no other option whatsoever (the user's literal request).
const List<TailoringGradeOption> tailoringGrades = [
  TailoringGradeOption(code: '1', label: 'A'),
  TailoringGradeOption(code: '2', label: 'B'),
  TailoringGradeOption(code: '3', label: 'AA'),
  TailoringGradeOption(code: '4', label: 'BB'),
];

/// حرف فئة الخياط المدمج في تسمية العائلة — فارغ يعني بلا فئة.
/// The grade embedded in the family label; empty means no grade.
String tailoringFamilyGrade(int? family, TailoringCreateReference? reference) {
  for (final f in reference?.families ?? const []) {
    if (f.value == family) {
      for (final g in tailoringGrades) {
        if (f.label2.endsWith(g.label)) return g.label;
      }
    }
  }

  return '';
}

/// العائلة الناتجة من نمط الأساس وفئة الخياط: نبحث عن عائلة تسميتها = الأساس + الحرف
/// (مثال مقيس: قطري + A ⇒ قطريA = 4). إن لم توجد عائلة مطابقة يبقى نمط الأساس.
/// The family composed from a base style and a grade: the family whose label equals
/// base + letter (measured: قطري + A ⇒ قطريA = 4); without a match the base stays.
int? tailoringComposeFamily(
  int? baseFamily,
  TailoringGradeOption? grade,
  TailoringCreateReference? reference,
) {
  if (baseFamily == null) return null;

  if (grade == null) return baseFamily;

  String? baseLabel;
  for (final f in reference?.families ?? const []) {
    if (f.value == baseFamily) {
      baseLabel = f.label2;
      break;
    }
  }

  if (baseLabel == null) return baseFamily;

  for (final f in reference?.families ?? const []) {
    if (f.label2 == baseLabel + grade.label) return f.value;
  }

  // لا عائلة بهذا الاسم في القاموس — يبقى نمط الأساس بياناتٍ سليمة.
  // No family with that name exists — the base style stays, keeping the data valid.
  return baseFamily;
}

/// عرض نوع العرض بمقاسه كما يطلبه المستخدم: (عرضين/58)، (عرض/38)، (عرض44/44)، (عرض68/68).
/// The width shown with its size as requested: (عرضين/58), (عرض/38) and so on.
String tailoringWidthDisplay(String? clothType) {
  switch (clothType) {
    case 'عرضين':
      return 'عرضين/58';
    case 'عرض':
      return 'عرض/38';
    case 'عرض44':
      return 'عرض44/44';
    case 'عرض68':
      return 'عرض68/68';
    default:
      return clothType ?? '—';
  }
}

/// قيمة مواصفة من PRO_DTYPE بمعرفها (PRODID) ومجموعتها (تؤثر في حساب القماش).
/// A spec value from PRO_DTYPE with its PRODID identifier and group.
class TailoringSpecOption {
  final String value;
  final int? group;
  final int? prodid;

  const TailoringSpecOption({required this.value, this.group, this.prodid});

  factory TailoringSpecOption.fromJson(Map<String, dynamic> json) {
    return TailoringSpecOption(
      value: tailoringText(json, 'value') ?? '',
      group: tailoringInt(json, 'group'),
      prodid: tailoringInt(json, 'prodid'),
    );
  }

  /// النص المعروض باسمه ومعرفه كما طلب المستخدم / the display text with its PRODID.
  String get display => prodid == null ? value : '$prodid-$value';
}

/// اقتراحات المواصفات الافتراضية لنوع معين من DEFAULT_REQUESTS.
/// The default spec suggestions for one type from DEFAULT_REQUESTS.
class TailoringDefaultRequest {
  final int? typeno;
  final String? buttonType;
  final String? buttonNo;
  final String? comCabakType;
  final String? neckType;
  final String? pocketOrWithout;
  final String? gabzorType;
  final String? mobilePocket;
  final String? penPocket;

  const TailoringDefaultRequest({
    this.typeno,
    this.buttonType,
    this.buttonNo,
    this.comCabakType,
    this.neckType,
    this.pocketOrWithout,
    this.gabzorType,
    this.mobilePocket,
    this.penPocket,
  });

  factory TailoringDefaultRequest.fromJson(Map<String, dynamic> json) {
    return TailoringDefaultRequest(
      typeno: tailoringInt(json, 'typeno'),
      buttonType: tailoringText(json, 'button_type'),
      buttonNo: tailoringText(json, 'button_no'),
      comCabakType: tailoringText(json, 'com_cabak_type'),
      neckType: tailoringText(json, 'neck_type'),
      pocketOrWithout: tailoringText(json, 'pocket_or_without'),
      gabzorType: tailoringText(json, 'gabzor_type'),
      mobilePocket: tailoringText(json, 'mobile_pocket'),
      penPocket: tailoringText(json, 'pen_pocket'),
    );
  }
}

/// صف من المقاسات الافتراضية الـ138 — مفاتيح (l1, l5) وقيم l2..l10.
/// One of the 138 default-measurement rows — keyed by (l1, l5) with l2..l10 values.
class TailoringDefaultMeasure {
  final double? l1;
  final double? l5;
  final Map<String, double?> values;

  const TailoringDefaultMeasure({this.l1, this.l5, this.values = const {}});

  factory TailoringDefaultMeasure.fromJson(Map<String, dynamic> json) {
    final values = <String, double?>{};

    for (final field in const [
      'l2',
      'l3',
      'l4',
      'l6',
      'l7',
      'l8',
      'l9',
      'l10',
    ]) {
      values[field] = tailoringDouble(json, field);
    }

    return TailoringDefaultMeasure(
      l1: tailoringDouble(json, 'l1'),
      l5: tailoringDouble(json, 'l5'),
      values: values,
    );
  }
}

/// حدود حقول المقاسات المقبولة (أدنى – أعلى) كما حددها المستخدم حرفياً.
/// The accepted bounds (min – max) of the measurement fields, exactly as the user defined.
const Map<String, (double, double)> tailoringMeasureBounds = {
  'l1': (15, 70), // الطول / the length
  'l5': (10, 40), // العرض / the width
  'l2': (8, 23), // الكتف / the shoulder
  'l3': (7, 30), // طول اليد / the sleeve
  'l4': (8, 23), // الرقبه / the neck
  'l6': (4, 15), // تنزيله اليد / the cuff drop
  'l7': (3, 10), // وسط اليد / the wrist
  'l8': (10, 40), // الخطوه / the step
  'l9': (8, 20), // طول الجبزور / the gabzor length
  'l10': (4, 13), // طول الكبك / the clasp length
};

/// حدود مقياس أو null / a measure's bounds or null.
(double, double)? tailoringBoundsOf(String field) =>
    tailoringMeasureBounds[field];

/// تحقق من قيمة مقياس: يُعيد نص الخطأ أو null عند الصحة — الحقل الفارغ يُترك لفحص
/// الإلزامية.
/// Validate one measure value: the error text, or null when valid — a blank is left
/// to the required-check.
String? tailoringMeasureError(String field, double? value) {
  final bounds = tailoringBoundsOf(field);

  if (value == null || bounds == null) return null;

  final (min, max) = bounds;

  if (value < min || value > max) {
    return 'يجب أن يكون بين ${tailoringNumberText(min)} و ${tailoringNumberText(max)}';
  }

  return null;
}

/// رقم بلا أصفار زائدة للعرض / a number without trailing zeros, for display.
String tailoringNumberText(double v) =>
    v == v.roundToDouble() ? v.round().toString() : v.toString();

/// حساب مرجعي من الحمولة / a reference account.
class TailoringAccountOption {
  final int accNo;
  final String? name;

  const TailoringAccountOption({required this.accNo, this.name});

  factory TailoringAccountOption.fromJson(Map<String, dynamic> json) {
    return TailoringAccountOption(
      accNo: tailoringInt(json, 'acc_no') ?? 0,
      name: tailoringText(json, 'name'),
    );
  }

  String get label => name ?? 'حساب $accNo';
}

/// عرض قماش مع كوده في جدول الاحتساب الاحتياطي.
/// A fabric width with its code in the fallback calculation table.
class TailoringWidthOption {
  final String value;
  final String? label;
  final int? widthType;

  const TailoringWidthOption({required this.value, this.label, this.widthType});

  factory TailoringWidthOption.fromJson(Map<String, dynamic> json) {
    return TailoringWidthOption(
      value: tailoringText(json, 'value') ?? '',
      label: tailoringText(json, 'label'),
      widthType: tailoringInt(json, 'width_type'),
    );
  }

  String get label2 => label ?? value;
}

/// لون من SANFS_COLOR / a color from SANFS_COLOR.
class TailoringColorOption {
  final int value;
  final String? label;

  const TailoringColorOption({required this.value, this.label});

  factory TailoringColorOption.fromJson(Map<String, dynamic> json) {
    return TailoringColorOption(
      value: tailoringInt(json, 'value') ?? 0,
      label: tailoringText(json, 'label'),
    );
  }

  String get label2 => label ?? 'لون $value';
}

/// حمولة مرجع الإنشاء الكاملة من `GET /tailoring/create/reference`.
/// The full creation reference served by `GET /tailoring/create/reference`.
class TailoringCreateReference {
  final TailoringNextNumbers? next;
  final List<TailoringFamilyOption> families;
  final Map<String, List<TailoringSpecOption>> specs;
  final List<TailoringDefaultRequest> defaultRequests;
  final List<TailoringDefaultMeasure> defaultMeasurements;
  final List<TailoringWidthOption> widthTypes;
  final List<TailoringColorOption> colors;
  final List<TailoringAccountOption> creditAccounts;
  final List<TailoringAccountOption> cashAccounts;
  final List<TailoringAccountOption> bankAccounts;
  final List<String> paymentMethods;
  final Map<String, String> measureLabels;

  /// حساب العربون الافتراضي — صندوق المستخدم (APP_USERS.CASH_ACC_NO) أو الصندوق الرئيسي.
  /// The default deposit account — the user's cash account or the main cash box.
  final int? defaultCashAccount;

  final int maxModels;
  final int maxPieces;
  final int maxText;

  const TailoringCreateReference({
    this.next,
    this.families = const [],
    this.specs = const {},
    this.defaultRequests = const [],
    this.defaultMeasurements = const [],
    this.widthTypes = const [],
    this.colors = const [],
    this.creditAccounts = const [],
    this.cashAccounts = const [],
    this.bankAccounts = const [],
    this.paymentMethods = const [],
    this.measureLabels = const {},
    this.defaultCashAccount,
    this.maxModels = 20,
    this.maxPieces = 200,
    this.maxText = 180,
  });

  factory TailoringCreateReference.fromJson(Map<String, dynamic> json) {
    List<T> list<T>(String key, T Function(Map<String, dynamic>) reader) {
      final raw = tailoringField(json, key);
      if (raw is! List) return <T>[];
      return raw
          .whereType<Map>()
          .map((e) => reader(Map<String, dynamic>.from(e)))
          .toList();
    }

    final specsRaw = tailoringField(json, 'specs');
    final specs = <String, List<TailoringSpecOption>>{};

    if (specsRaw is Map) {
      specsRaw.forEach((k, v) {
        if (v is List) {
          specs[k.toString()] =
              v
                  .whereType<Map>()
                  .map(
                    (e) => TailoringSpecOption.fromJson(
                      Map<String, dynamic>.from(e),
                    ),
                  )
                  .toList();
        }
      });
    }

    final accounts = tailoringField(json, 'accounts');
    List<TailoringAccountOption> accountList(String key) {
      if (accounts is! Map) return const [];
      final raw = tailoringField(Map<String, dynamic>.from(accounts), key);
      if (raw is! List) return const [];
      return raw
          .whereType<Map>()
          .map(
            (e) =>
                TailoringAccountOption.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
    }

    final labels = tailoringField(json, 'measure_labels');
    final measureLabels = <String, String>{};
    if (labels is Map) {
      labels.forEach((k, v) {
        if (v == null) return;
        final text = v.toString().trim();
        if (text.isNotEmpty) measureLabels[k.toString()] = text;
      });
    }

    final limits = tailoringField(json, 'limits');
    final limitsMap =
        limits is Map
            ? Map<String, dynamic>.from(limits)
            : const <String, dynamic>{};

    final nextRaw = tailoringField(json, 'next');

    return TailoringCreateReference(
      next:
          nextRaw is Map
              ? TailoringNextNumbers.fromJson(
                Map<String, dynamic>.from(nextRaw),
              )
              : null,
      families: list('model_families', TailoringFamilyOption.fromJson),
      specs: specs,
      defaultRequests: list(
        'default_requests',
        TailoringDefaultRequest.fromJson,
      ),
      defaultMeasurements: list(
        'default_measurements',
        TailoringDefaultMeasure.fromJson,
      ),
      widthTypes: list('width_types', TailoringWidthOption.fromJson),
      colors: list('colors', TailoringColorOption.fromJson),
      creditAccounts: accountList('credit'),
      cashAccounts: accountList('cash'),
      bankAccounts: accountList('bank'),
      paymentMethods:
          (tailoringField(json, 'payment_methods') as List? ?? const [])
              .whereType<String>()
              .toList(),
      measureLabels: measureLabels,
      defaultCashAccount: tailoringInt(json, 'default_cash_account'),
      maxModels: tailoringInt(limitsMap, 'max_models') ?? 20,
      maxPieces: tailoringInt(limitsMap, 'max_pieces') ?? 200,
      maxText: tailoringInt(limitsMap, 'max_text') ?? 180,
    );
  }

  /// تسمية مقياس مع الرجوع إلى المفتاح / a measure label falling back to its key.
  String labelFor(String key) {
    final label = measureLabels[key];
    return label == null || label.trim().isEmpty ? key : label;
  }

  /// اقتراحات المواصفات لنوع معين / the spec suggestions for one type.
  TailoringDefaultRequest? suggestionFor(int family) {
    final typeno = 300 + family;
    for (final r in defaultRequests) {
      if (r.typeno == typeno) return r;
    }
    return null;
  }
}

/// عميل من بحث الإنشاء — رقمه واسمه وحسابه ورصيده وأرقامه.
/// A customer from the creation search — number, name, ledger, balance and phones.
class TailoringCustomerOption {
  final int custNo;
  final String? custName;
  final String? tel1;
  final String? tel2;
  final String? address;
  final int? accNo;
  final bool stopped;

  /// رصيد العميل من حركات ENTRY_SUB المقيّدة بحسابه ورقمه — يُعرض في بطاقة الاختيار.
  /// The customer's balance from ENTRY_SUB movements scoped by account and number.
  final double? accBalance;

  const TailoringCustomerOption({
    required this.custNo,
    this.custName,
    this.tel1,
    this.tel2,
    this.address,
    this.accNo,
    this.stopped = false,
    this.accBalance,
  });

  factory TailoringCustomerOption.fromJson(Map<String, dynamic> json) {
    return TailoringCustomerOption(
      custNo: tailoringInt(json, 'cust_no') ?? 0,
      custName: tailoringText(json, 'cust_name'),
      tel1: tailoringPlainText(json, 'tel1'),
      tel2: tailoringPlainText(json, 'tel2'),
      address: tailoringText(json, 'addr'),
      accNo: tailoringInt(json, 'acc_no'),
      stopped: (tailoringInt(json, 'stopping_cust') ?? 0) == 1,
      accBalance: tailoringDouble(json, 'acc_balance'),
    );
  }

  String get label => custName ?? 'عميل $custNo';

  /// تمثيل كامل لاسترجاع مسودة محلية — بلا إصلاح ترميز (المسودة UTF-8 محلية).
  /// A complete representation for local draft restore — no encoding repair (the
  /// draft is local UTF-8).
  Map<String, dynamic> toJson() => {
    'cust_no': custNo,
    'cust_name': custName,
    'tel1': tel1,
    'tel2': tel2,
    'addr': address,
    'acc_no': accNo,
    'stopping_cust': stopped ? 1 : 0,
    'acc_balance': accBalance,
  };

  /// الرصيد المنسق للعرض / the formatted balance.
  String get balanceLabel => tailoringNumber(accBalance, decimals: 2);
}

/// عامل من قائمة جاري العاملين (موظف/قصّاص/خياط) بحسابه المالي.
/// A worker from the worker-ledger list (employee/cutter/tailor) with its ledger.
class TailoringWorkerOption {
  final String type;
  final int? no;
  final String? name;
  final int? accNo;

  const TailoringWorkerOption({
    required this.type,
    this.no,
    this.name,
    this.accNo,
  });

  factory TailoringWorkerOption.fromJson(
    Map<String, dynamic> json, {
    required String type,
  }) {
    return TailoringWorkerOption(
      type: type,
      no: tailoringInt(json, 'no'),
      name: tailoringText(json, 'name'),
      accNo: tailoringInt(json, 'acc_no'),
    );
  }

  String get typeLabel {
    switch (type) {
      case 'employee':
      case 'employees':
        return 'موظف';
      case 'cutter':
      case 'cutters':
        return 'قصّاص';
      case 'tailor':
      case 'tailors':
        return 'خياط';
      default:
        return type;
    }
  }

  String get label => name ?? 'عامل $no';

  /// تمثيل كامل لاسترجاع مسودة محلية / a complete representation for local draft restore.
  Map<String, dynamic> toJson() => {
    'worker_type': type,
    'worker_no': no,
    'worker_name': name,
    'acc_no': accNo,
  };

  /// قراءة عامل من مسودة محلية / read a worker from a local draft.
  factory TailoringWorkerOption.fromDraftJson(Map<String, dynamic> json) {
    return TailoringWorkerOption(
      type: json['worker_type']?.toString() ?? '',
      no: tailoringInt(json, 'worker_no'),
      name: json['worker_name']?.toString(),
      accNo: tailoringInt(json, 'acc_no'),
    );
  }
}

/// موديل سابق للعميل — مرجع الاختيار في «مقاسات سابقة».
/// A customer's previous model — the pick reference in "previous measurements".
class TailoringPreviousModelRef {
  final int? billNo;
  final int? year;
  final int? seqNo;
  final int? family;
  final String? typeName;
  final String? beneficiary;
  final int? manualBillNo;
  final String? date;
  final int piecesCount;
  final int? custNo;
  final String? custName;

  /// هاتف العميل من الفاتورة — يدعم البحث برقم الهاتف في نافذة المقاسات السابقة.
  /// The customer's phone from the bill — enables phone search in the previous-models
  /// window.
  final String? phone;

  const TailoringPreviousModelRef({
    this.billNo,
    this.year,
    this.seqNo,
    this.family,
    this.typeName,
    this.beneficiary,
    this.manualBillNo,
    this.date,
    this.piecesCount = 0,
    this.custNo,
    this.custName,
    this.phone,
  });

  factory TailoringPreviousModelRef.fromJson(Map<String, dynamic> json) {
    return TailoringPreviousModelRef(
      billNo: tailoringInt(json, 'bill_no'),
      year: tailoringInt(json, 'year'),
      seqNo: tailoringInt(json, 'seq_no'),
      family: tailoringInt(json, 'shape_style_no'),
      typeName: tailoringText(json, 'type_name'),
      beneficiary: tailoringText(json, 'beneficiary'),
      manualBillNo: tailoringInt(json, 'manual_bill_no'),
      date: tailoringPlainText(json, 'date'),
      piecesCount: tailoringInt(json, 'pieces_count') ?? 0,
      custNo: tailoringInt(json, 'cust_no'),
      custName: tailoringText(json, 'cust_name'),
      phone: tailoringPlainText(json, 'phone'),
    );
  }

  String get label => tailoringJoin([
    typeName,
    beneficiary,
    'فاتورة ${manualBillNo ?? billNo}',
    date,
  ]);
}

/// صفحة من المقاسات السابقة مع حالة وجود صفحات لاحقة.
/// A page of previous models with an indicator for more results.
class TailoringPreviousModelsPage {
  final List<TailoringPreviousModelRef> items;
  final int page;
  final int limit;
  final bool hasMore;
  final String scope;

  const TailoringPreviousModelsPage({
    required this.items,
    required this.page,
    required this.limit,
    required this.hasMore,
    required this.scope,
  });
}

/// تفصيل موديل سابق — المقاسات والمواصفات بلا أقمشة (تُختار من جديد).
/// One previous model in full — measurements and specs, no fabrics (picked fresh).
class TailoringPreviousModelDetail {
  final int? billNo;
  final int? year;
  final int? seqNo;
  final int? family;
  final String? typeName;
  final String? beneficiary;
  final String? notes;
  final Map<String, double?> measurements;
  final Map<String, String?> specs;

  const TailoringPreviousModelDetail({
    this.billNo,
    this.year,
    this.seqNo,
    this.family,
    this.typeName,
    this.beneficiary,
    this.notes,
    this.measurements = const {},
    this.specs = const {},
  });

  factory TailoringPreviousModelDetail.fromJson(Map<String, dynamic> json) {
    final rawMeasures = tailoringField(json, 'measurements');
    final measures = <String, double?>{};
    if (rawMeasures is Map) {
      rawMeasures.forEach((k, v) {
        measures[k.toString()] =
            v == null ? null : double.tryParse(v.toString());
      });
    }

    final rawSpecs = tailoringField(json, 'specs');
    final specs = <String, String?>{};
    if (rawSpecs is Map) {
      rawSpecs.forEach((k, v) {
        specs[k.toString()] = v?.toString();
      });
    }

    return TailoringPreviousModelDetail(
      billNo: tailoringInt(json, 'bill_no'),
      year: tailoringInt(json, 'year'),
      seqNo: tailoringInt(json, 'seq_no'),
      family: tailoringInt(json, 'shape_style_no'),
      typeName: tailoringText(json, 'type_name'),
      beneficiary: tailoringText(json, 'beneficiary'),
      notes: tailoringText(json, 'notes'),
      measurements: measures,
      specs: specs,
    );
  }
}

/// قماش رئيسي متوفر / an available main fabric.
class TailoringFabricOption {
  final int? sanfNo;
  final String? name;
  final String? partNo;
  final String? category;
  final double? available;

  const TailoringFabricOption({
    this.sanfNo,
    this.name,
    this.partNo,
    this.category,
    this.available,
  });

  factory TailoringFabricOption.fromJson(Map<String, dynamic> json) {
    return TailoringFabricOption(
      sanfNo: tailoringInt(json, 'sanf_no'),
      name: tailoringText(json, 'sanf_name'),
      partNo: tailoringPlainText(json, 'part_no'),
      category: tailoringText(json, 'category'),
      available: tailoringDouble(json, 'available'),
    );
  }

  String get label => name ?? 'قماش $sanfNo';
}

/// قماش فرعي متوفر (متغير لون/مقاس) مع توفّره وآخر عرض مستخدم له.
/// An available fabric variant (color/size) with its availability and last used width.
class TailoringFabricVariant {
  final int? sanfDno;
  final String? name;
  final String? partNo;
  final int? colorNo;
  final String? colorText;
  final double? available;

  /// آخر عرض قماش مستخدم لهذا الفرعي من تاريخ القطع — يُعرض للقراءة فقط
  /// (طلب المستخدم: العرض يُجلب تلقائياً من تفاصيل القماش ولا يُختار).
  /// The width last used for this variant from cutting history — displayed read-only
  /// (user request: the width is fetched automatically, never picked).
  final String? clothType;

  const TailoringFabricVariant({
    this.sanfDno,
    this.name,
    this.partNo,
    this.colorNo,
    this.colorText,
    this.available,
    this.clothType,
  });

  factory TailoringFabricVariant.fromJson(Map<String, dynamic> json) {
    return TailoringFabricVariant(
      sanfDno: tailoringInt(json, 'sanf_dno'),
      name: tailoringText(json, 'sanf_dname'),
      partNo: tailoringPlainText(json, 'part_no'),
      colorNo: tailoringInt(json, 'color_no'),
      colorText:
          tailoringText(json, 'color_text') ??
          tailoringText(json, 'color_name'),
      available: tailoringDouble(json, 'available'),
      clothType: tailoringText(json, 'cloth_type'),
    );
  }

  String get label => name ?? 'قماش $sanfDno';

  /// العرض المعروض: من التاريخ أو «عرضين» الافتراضي كالنظام القديم.
  /// The displayed width: from history, falling back to the legacy عرضين default.
  String get displayWidth =>
      (clothType != null && clothType!.trim().isNotEmpty)
          ? clothType!
          : 'عرضين';
}

// ─────────────────────────────────────────────────────────────────────────────
// الاقتباس / the quote
// ─────────────────────────────────────────────────────────────────────────────

/// اقتباس قطعة: الاستهلاك والتسعير والتوفّر كما يحسبها الخادم.
/// A piece quote: consumption, pricing and availability as the server computes them.
class TailoringClothQuote {
  final double? hinsh;
  final double? yards;
  final double? hinsh1;
  final String? sharkh;
  final double? available;
  final bool enough;
  final int? typeno;
  final int? stylNo;
  final double? stkCost;
  final double? estimatedCost;
  final double? sanfCost;
  final double? defaultPrice;
  final String pricingStatus;
  final String? pricingMessage;

  /// معاينة رقم الطلب الفرعي (MULTI_CLOTHS.OHDID) — تقديرية لأن الاعتماد يتم عند الحفظ.
  /// The sub-order number (OHDID) preview — an estimate; the real one composes at save.
  final int? ohdidPreview;

  const TailoringClothQuote({
    this.hinsh,
    this.yards,
    this.hinsh1,
    this.sharkh,
    this.available,
    this.enough = true,
    this.typeno,
    this.stylNo,
    this.stkCost,
    this.estimatedCost,
    this.sanfCost,
    this.defaultPrice,
    this.pricingStatus = 'calculated',
    this.pricingMessage,
    this.ohdidPreview,
  });

  factory TailoringClothQuote.fromJson(Map<String, dynamic> json) {
    return TailoringClothQuote(
      hinsh: tailoringDouble(json, 'hinsh'),
      yards: tailoringDouble(json, 'yards'),
      hinsh1: tailoringDouble(json, 'hinsh1'),
      sharkh: tailoringText(json, 'sharkh'),
      available: tailoringDouble(json, 'available'),
      enough: (tailoringInt(json, 'enough') ?? 1) == 1,
      typeno: tailoringInt(json, 'typeno'),
      stylNo: tailoringInt(json, 'styl_no'),
      stkCost: tailoringDouble(json, 'stk_cost'),
      estimatedCost: tailoringDouble(json, 'estimated_cost'),
      sanfCost: tailoringDouble(json, 'sanf_cost'),
      defaultPrice: tailoringDouble(json, 'default_price'),
      pricingStatus: tailoringPlainText(json, 'pricing_status') ?? 'calculated',
      pricingMessage: tailoringText(json, 'pricing_message'),
      ohdidPreview: tailoringInt(json, 'ohdid_preview'),
    );
  }

  /// هل التسعير الآلي نجح؟ / did the automatic pricing succeed?
  bool get calculated => pricingStatus == 'calculated' && defaultPrice != null;

  /// رسالة الحالة للعرض / the status message for display.
  String get statusMessage {
    switch (pricingStatus) {
      case 'calculated':
        return 'سعر محسوب آلياً';
      case 'manual_required':
        return pricingMessage ?? 'أدخل السعر يدوياً';
      case 'category_unknown':
        return pricingMessage ?? 'فئة القماش غير معروفة — أدخل السعر يدوياً';
      case 'cost_missing':
        return pricingMessage ?? 'التكلفة غير متوفرة — أدخل السعر يدوياً';
      default:
        return pricingMessage ?? '';
    }
  }

  /// تحذير التوفر — مرئي غير مانع (الخصم مؤجل للقص بقرار معتمد).
  /// The availability warning — visible, not blocking (deduction deferred by decision).
  String? get availabilityWarning {
    final avail = available;
    final need = yards;

    if (avail == null || need == null) return null;
    if (avail < need) {
      return 'المتوفر ${tailoringNumber(avail)} ياردة فقط من ${tailoringNumber(need)}';
    }

    return null;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// المسودات / the drafts
// ─────────────────────────────────────────────────────────────────────────────

/// قطعة مسودة (قماش الفاتورة) — السعر نهائي المستخدم والاستهلاك معروض فقط.
/// A draft piece (the bill's fabric) — the price is the user's final; consumption is display.
class TailoringPieceDraft {
  /// هوية محلية لربط عناصر الواجهة بالقطعة عبر التعديلات.
  /// A local identity so UI elements stay bound across edits.
  static int _nextLocalId = 0;

  final int localId;

  /// معرّف القطعة في Oracle عند تعديل فاتورة موجودة.
  /// The Oracle piece id when editing an existing invoice.
  final int? serverSeqNo1;

  final int sanfNo;
  final int sanfDno;
  final String clothName;
  final String clothType;
  final int? colorNo;
  final String? colorText;
  final bool gabzorHand;
  final bool tatryzIn;
  final int? tatryzNo;

  /// رقم الزر — لكل قماش على حدة كما يخزنه القديم في MULTI_CLOTHS.BUTTONNO،
  /// ونص في المسودة لأن الحقل يُكتب فيه، ويُرسل عدداً صحيحاً.
  /// The button number — per fabric, as the legacy stores it in MULTI_CLOTHS.BUTTONNO;
  /// draft text because it is typed, sent as a whole number.
  final String? buttonNo;
  final bool habnaDuabl;
  final double? hinsh;
  final double? yards;
  final double? hinsh1;
  final String? sharkh;
  final double price;
  final int fromStore;
  final double? sanfCost;
  final double? stkCost;

  /// توفّر القماش لحظة الاقتباس — للتحذير المرئي غير المانع فقط.
  /// The fabric's availability at quote time — for the visible, non-blocking warning only.
  final double? available;

  /// السعر الافتراضي المحسوب — مرجع زر «استعادة».
  /// The computed default price — the "restore" button's reference.
  final double? defaultPrice;

  /// معاينة رقم الطلب الفرعي لحظة إضافة القطعة — تُعرض في نافذة تعديل القماش.
  /// The sub-order number (OHDID) preview captured when the piece was added — shown in
  /// the fabric edit window.
  final int? ohdidPreview;

  TailoringPieceDraft({
    int? localId,
    this.serverSeqNo1,
    required this.sanfNo,
    required this.sanfDno,
    required this.clothName,
    required this.clothType,
    this.colorNo,
    this.colorText,
    this.gabzorHand = false,
    this.tatryzIn = false,
    this.tatryzNo,
    this.buttonNo,
    this.habnaDuabl = false,
    this.hinsh,
    this.yards,
    this.hinsh1,
    this.sharkh,
    required this.price,
    this.fromStore = 1,
    this.sanfCost,
    this.stkCost,
    this.available,
    this.defaultPrice,
    this.ohdidPreview,
  }) : localId = localId ?? ++_nextLocalId;

  /// القطعة بعد إعادة اقتباسها — الاستهلاك والتكلفة من الاقتباس الجديد، والسعر يتبع
  /// التسعير الجديد ما لم يكن المستخدم قد عدّله يدوياً (طلب المستخدم: تعديل المقاسات
  /// أو المواصفات يعيد حساب التكلفة والتسعيرة للأقمشة التابعة للموديل).
  /// The piece after a re-quote — consumption and cost from the new quote; the price
  /// follows the new pricing unless the user had overridden it by hand (user request:
  /// editing measurements or specs recomputes the model's fabrics).
  TailoringPieceDraft withQuote(
    TailoringClothQuote quote, {
    bool preservePrice = false,
  }) {
    final priceWasDefault = defaultPrice == null || price == defaultPrice;
    final newPrice = quote.defaultPrice ?? defaultPrice;

    return TailoringPieceDraft(
      localId: localId,
      serverSeqNo1: serverSeqNo1,
      sanfNo: sanfNo,
      sanfDno: sanfDno,
      clothName: clothName,
      clothType: clothType,
      colorNo: colorNo,
      colorText: colorText,
      gabzorHand: gabzorHand,
      tatryzIn: tatryzIn,
      tatryzNo: tatryzNo,
      buttonNo: buttonNo,
      habnaDuabl: habnaDuabl,
      hinsh: quote.hinsh ?? hinsh,
      yards: quote.yards ?? yards,
      hinsh1: quote.hinsh1 ?? hinsh1,
      sharkh: quote.sharkh ?? sharkh,
      price: !preservePrice && priceWasDefault && newPrice != null
          ? newPrice
          : price,
      fromStore: fromStore,
      sanfCost: quote.sanfCost ?? sanfCost,
      stkCost: quote.stkCost ?? stkCost,
      available: quote.available ?? available,
      defaultPrice: preservePrice
          ? defaultPrice
          : (quote.defaultPrice ?? defaultPrice),
      ohdidPreview: ohdidPreview,
    );
  }

  /// القطعة نفسها بقماش آخر — تبقى بهويتها المخزّنة: المعرّف المحلي ومعرّف Oracle
  /// (serverSeqNo1) والأعلام ورقم الطلب الفرعي، ويأتي القماش والاستهلاك والتكلفة
  /// والسعر من القطعة المختارة في نافذتي الاختيار. تُستخدم في وضع التعديل الكامل
  /// كي يتغيّر القماش بتحديث الصف نفسه لا بحذفه وإدراج قطعة بمعرّف جديد.
  /// The same piece with another fabric — it keeps its stored identity: the local id,
  /// the Oracle id (serverSeqNo1), the flags and the sub-order number, while the
  /// fabric, consumption, cost and price come from the piece picked in the two
  /// selection windows. Used in the full-edit mode so a fabric change updates the
  /// same row instead of deleting it and inserting a piece with a new id.
  TailoringPieceDraft withFabric(TailoringPieceDraft picked) =>
      TailoringPieceDraft(
        localId: localId,
        serverSeqNo1: serverSeqNo1,
        sanfNo: picked.sanfNo,
        sanfDno: picked.sanfDno,
        clothName: picked.clothName,
        clothType: picked.clothType,
        colorNo: picked.colorNo,
        colorText: picked.colorText,
        gabzorHand: gabzorHand,
        tatryzIn: tatryzIn,
        tatryzNo: tatryzNo,
        buttonNo: buttonNo,
        habnaDuabl: habnaDuabl,
        hinsh: picked.hinsh,
        yards: picked.yards,
        hinsh1: picked.hinsh1,
        sharkh: picked.sharkh,
        price: picked.price,
        fromStore: picked.fromStore,
        sanfCost: picked.sanfCost,
        stkCost: picked.stkCost,
        available: picked.available,
        defaultPrice: picked.defaultPrice,
        ohdidPreview: ohdidPreview,
      );

  /// تسمية العرض المركبة / the composed display label.
  String get displayLabel => tailoringJoin([
    clothName,
    tailoringNumber(hinsh, decimals: 0).isEmpty
        ? null
        : '${tailoringNumber(hinsh)} هنش',
    sharkh,
  ]);

  /// تحذير التوفر — مرئي غير مانع (الخصم مؤجل للقص بقرار معتمد).
  /// The availability warning — visible, non-blocking (deduction deferred by decision).
  String? get availabilityWarningText {
    if (fromStore == 2) return null;

    final avail = available;
    final need = yards;

    if (avail == null || need == null) return null;
    if (avail < need) {
      return 'المتوفر ${tailoringNumber(avail, decimals: 1)} ياردة فقط — التخصم يُنفذ عند القص';
    }

    return null;
  }

  TailoringPieceDraft copyWith({
    String? clothName,
    String? clothType,
    int? colorNo,
    String? colorText,
    bool? gabzorHand,
    bool? tatryzIn,
    int? tatryzNo,
    bool clearTatryzNo = false,
    String? buttonNo,
    bool? habnaDuabl,
    double? hinsh,
    double? yards,
    double? hinsh1,
    String? sharkh,
    double? price,
    int? fromStore,
    double? sanfCost,
    double? stkCost,
  }) {
    return TailoringPieceDraft(
      localId: localId,
      serverSeqNo1: serverSeqNo1,
      sanfNo: sanfNo,
      sanfDno: sanfDno,
      clothName: clothName ?? this.clothName,
      clothType: clothType ?? this.clothType,
      colorNo: colorNo ?? this.colorNo,
      colorText: colorText ?? this.colorText,
      gabzorHand: gabzorHand ?? this.gabzorHand,
      tatryzIn: tatryzIn ?? this.tatryzIn,
      tatryzNo: clearTatryzNo ? null : (tatryzNo ?? this.tatryzNo),
      buttonNo: buttonNo ?? this.buttonNo,
      habnaDuabl: habnaDuabl ?? this.habnaDuabl,
      hinsh: hinsh ?? this.hinsh,
      yards: yards ?? this.yards,
      hinsh1: hinsh1 ?? this.hinsh1,
      sharkh: sharkh ?? this.sharkh,
      price: price ?? this.price,
      fromStore: fromStore ?? this.fromStore,
      sanfCost: sanfCost ?? this.sanfCost,
      stkCost: stkCost ?? this.stkCost,
      available: available,
      defaultPrice: defaultPrice,
      ohdidPreview: ohdidPreview,
    );
  }

  Map<String, dynamic> toJson() => {
    if (serverSeqNo1 != null) 'seq_no1': serverSeqNo1,
    'sanf_no': sanfNo,
    'sanf_dno': sanfDno,
    'cloth_type': clothType,
    'price': price,
    'from_store': fromStore,
    'gabzor_hand': gabzorHand,
    'tatryz_in': tatryzIn,
    if (tatryzNo != null) 'tatryz_no': tatryzNo,
    // رقم الزر لكل قطعة على حدة — عدداً صحيحاً / the per-piece button number, whole.
    if (int.tryParse((buttonNo ?? '').trim()) case final int buttonNoValue)
      'button_no': buttonNoValue,
    'habna_duabl': habnaDuabl,
  };
}

/// مواصفات موديل مسودة / a draft model's specs.
class TailoringSpecsDraft {
  String? buttonType;
  String? buttonNo;
  int? buttonsNum;
  String? comCabakType;
  String? neckType;
  String? pocketOrWithout;
  String? gabzorType;
  String? mobilePocket;
  String? penPocket;
  String? hegaziType;

  /// حرف فئة الخياط كما يخزنه النظام القديم في TIPPER_TYPE (A/B/AA/BB).
  /// The tailor-grade letter the legacy stores in TIPPER_TYPE (A/B/AA/BB).
  String? tipperType;

  TailoringSpecsDraft({this.buttonType});

  /// تطبيق اقتراحات الخادم على الحقول الفارغة فقط — المختار يدوياً لا يُمس.
  /// Apply the server suggestions to blank fields only — a manual pick is never touched.
  void applySuggestion(TailoringDefaultRequest? r) {
    if (r == null) return;
    buttonType ??= r.buttonType;
    buttonNo ??= r.buttonNo;
    comCabakType ??= r.comCabakType;
    neckType ??= r.neckType;
    pocketOrWithout ??= r.pocketOrWithout;
    gabzorType ??= r.gabzorType;
    mobilePocket ??= r.mobilePocket;
    penPocket ??= r.penPocket;
  }

  /// نسخة مستقلة من المواصفات / an independent copy of the specs.
  TailoringSpecsDraft copy() =>
      TailoringSpecsDraft()
        ..buttonType = buttonType
        ..buttonNo = buttonNo
        ..buttonsNum = buttonsNum
        ..comCabakType = comCabakType
        ..neckType = neckType
        ..pocketOrWithout = pocketOrWithout
        ..gabzorType = gabzorType
        ..mobilePocket = mobilePocket
        ..penPocket = penPocket
        ..hegaziType = hegaziType
        ..tipperType = tipperType;

  /// الحقول الإلزامية في المواصفات: الاسم العربي لكل حقل ناقص أو فارغ.
  /// «رقم الزر» اختياري — يمكن حفظ الموديل بدونه (طلب المستخدم الحرفي).
  /// The mandatory spec fields: the Arabic name of each missing or blank one.
  /// "Button No" is optional — the model saves without it (the user's literal request).
  static const requiredFields = <String, String>{
    'button_type': 'نوع الأزرار',
    'com_cabak_type': 'نوع الكم',
    'neck_type': 'نوع الرقبة',
    'pocket_or_without': 'الجيب الجانبي',
    'gabzor_type': 'نوع الجبزور',
    'mobile_pocket': 'جيب الصدر',
  };

  /// أسماء الحقول الإلزامية غير المعبأة / the names of the blank mandatory fields.
  List<String> missingRequired() {
    final values = <String, String?>{
      'button_type': buttonType,
      'com_cabak_type': comCabakType,
      'neck_type': neckType,
      'pocket_or_without': pocketOrWithout,
      'gabzor_type': gabzorType,
      'mobile_pocket': mobilePocket,
    };

    return [
      for (final e in requiredFields.entries)
        if (values[e.key] == null || values[e.key]!.trim().isEmpty) e.value,
    ];
  }

  Map<String, dynamic> toJson() => {
    'button_type': buttonType ?? '',
    if (buttonNo != null && buttonNo!.trim().isNotEmpty)
      'button_no': buttonNo!.trim(),
    if (buttonsNum != null) 'buttons_num': buttonsNum,
    if (comCabakType != null && comCabakType!.trim().isNotEmpty)
      'com_cabak_type': comCabakType!.trim(),
    if (neckType != null && neckType!.trim().isNotEmpty)
      'neck_type': neckType!.trim(),
    if (pocketOrWithout != null && pocketOrWithout!.trim().isNotEmpty)
      'pocket_or_without': pocketOrWithout!.trim(),
    if (gabzorType != null && gabzorType!.trim().isNotEmpty)
      'gabzor_type': gabzorType!.trim(),
    if (mobilePocket != null && mobilePocket!.trim().isNotEmpty)
      'mobile_pocket': mobilePocket!.trim(),
    if (penPocket != null && penPocket!.trim().isNotEmpty)
      'pen_pocket': penPocket!.trim(),
    if (hegaziType != null && hegaziType!.trim().isNotEmpty)
      'hegazi_type': hegaziType!.trim(),
    if (tipperType != null && tipperType!.trim().isNotEmpty)
      'tipper_type': tipperType!.trim(),
  };
}

/// مقاسات موديل مسودة مع تتبع الحقول المعبة آلياً (لا يمس ما كتبه المستخدم).
/// A draft model's measurements tracking the auto-filled fields (user edits are never touched).
class TailoringMeasurementsDraft {
  static const fields = [
    'l1',
    'l2',
    'l3',
    'l4',
    'l5',
    'l6',
    'l7',
    'l8',
    'l9',
    'l10',
  ];

  final Map<String, TextEditingController> controllers;
  final Set<String> autoFilled;

  TailoringMeasurementsDraft({Map<String, TextEditingController>? controllers})
    : controllers =
          controllers ?? {for (final f in fields) f: TextEditingController()},
      autoFilled = {};

  /// نص قيمة مقياس / a measure's text value.
  String textOf(String field) => controllers[field]?.text ?? '';

  /// رقم المقياس أو null / the measure's number or null.
  double? valueOf(String field) {
    final s = textOf(field).trim();
    if (s.isEmpty) return null;
    return double.tryParse(s);
  }

  /// التعبئة الافتراضية: مرآة خوارزمية DEFAULT_MEASURMENT — تعمل فورياً بلا شبكة.
  /// The default fill: a mirror of DEFAULT_MEASURMENT — instant and network-free.
  ///
  /// • L1 >= 50 و L5 < 17 ⇒ MIN لكل حقل من صفوف نفس ROUND(L1).
  /// • L1 < 50 ⇒ صف واحد بنفس ROUND(L1) — التعدد لا يملأ (دلالة الأصل).
  /// • غير ذلك ⇒ صف واحد بنفس (ROUND(L1), ROUND(L5)) — التعدد لا يملأ.
  /// ثم الحقول الفارغة فقط تُملأ، وتُعلَّم آلية كي لا يكسرها تحديث لاحق.
  void applyDefaults(List<TailoringDefaultMeasure> rows) {
    final l1 = valueOf('l1');
    final l5 = valueOf('l5');

    if (l1 == null || l5 == null || rows.isEmpty) return;

    final r1 = l1.roundToDouble();
    final r5 = l5.roundToDouble();

    Map<String, double?>? picked;

    if (l1 >= 50 && l5 < 17) {
      final matching =
          rows
              .where((r) => r.l1 != null && r.l1!.roundToDouble() == r1)
              .toList();
      if (matching.isNotEmpty) {
        picked = {};
        for (final field in const [
          'l2',
          'l3',
          'l4',
          'l6',
          'l7',
          'l8',
          'l9',
          'l10',
        ]) {
          double? min;
          for (final row in matching) {
            final v = row.values[field];
            if (v != null && (min == null || v < min)) min = v;
          }
          picked[field] = min;
        }
      }
    } else if (l1 < 50) {
      final matching =
          rows
              .where((r) => r.l1 != null && r.l1!.roundToDouble() == r1)
              .toList();
      if (matching.length == 1) picked = matching.first.values;
    } else {
      final matching =
          rows
              .where(
                (r) =>
                    r.l1 != null &&
                    r.l5 != null &&
                    r.l1!.roundToDouble() == r1 &&
                    r.l5!.roundToDouble() == r5,
              )
              .toList();
      if (matching.length == 1) picked = matching.first.values;
    }

    if (picked == null) return;

    for (final field in const [
      'l2',
      'l3',
      'l4',
      'l6',
      'l7',
      'l8',
      'l9',
      'l10',
    ]) {
      final current = controllers[field];
      final isEmpty = current == null || current.text.trim().isEmpty;

      if (isEmpty && picked[field] != null) {
        final v = picked[field]!;
        final text =
            v == v.roundToDouble()
                ? v.round().toString()
                : v
                    .toStringAsFixed(2)
                    .replaceFirst(RegExp(r'0+$'), '')
                    .replaceFirst(RegExp(r'\.$'), '');
        controllers[field]?.text = text;
        autoFilled.add(field);
      }
    }
  }
}

/// موديل مسودة — العائلة والمستفيد والمقاسات والمواصفات وقطعه.
/// A draft model — the family, beneficiary, measurements, specs and its pieces.
class TailoringModelDraft {
  int? family;

  /// معرّف الموديل في Oracle عند تعديل فاتورة موجودة.
  /// The Oracle model id when editing an existing invoice.
  int? serverSeqNo;
  int? serverOhdId;

  /// فئة الخياط المختارة بنصها المعروض (1-A / 2-B / 3-AA / 4-BB) — كما حددها المستخدم.
  /// The selected tailor grade's display text, exactly as the user defines the options.
  String tailorGrade = '';
  String beneficiary = '';
  String notes = '';
  bool gabzorHand = false;

  /// موديل مؤجَّل («تأجيل الطلبات»): يُحفظ بلا المقاسات والمواصفات الإلزامية.
  /// A deferred model ("postpone orders"): saved without the mandatory measurements and specs.
  bool deferred = false;
  final TailoringMeasurementsDraft measurements;
  final TailoringSpecsDraft specs = TailoringSpecsDraft();
  final List<TailoringPieceDraft> pieces = [];

  TailoringModelDraft({this.family})
    : measurements = TailoringMeasurementsDraft();

  /// إجمالي القطع / the pieces' total.
  double get total => pieces.fold(0, (sum, p) => sum + p.price);

  /// نسخة عمل مستقلة (بمتحكمات نصية خاصة بها) للتحرير في النافذة — لا تُعتمد إلا
  /// عند النقر على «حفظ الموديل»، والخروج منها يترك الأصل كما هو.
  /// An independent working copy (with its own text controllers) for the editor window —
  /// adopted only on "save model"; leaving the window leaves the original untouched.
  TailoringModelDraft copyForEdit() {
    final copy =
        TailoringModelDraft(family: family)
          ..serverSeqNo = serverSeqNo
          ..serverOhdId = serverOhdId
          ..tailorGrade = tailorGrade
          ..beneficiary = beneficiary
          ..notes = notes
          ..gabzorHand = gabzorHand
          ..deferred = deferred;

    for (final f in TailoringMeasurementsDraft.fields) {
      copy.measurements.controllers[f]?.text = measurements.textOf(f);
      if (measurements.autoFilled.contains(f)) {
        copy.measurements.autoFilled.add(f);
      }
    }

    copy.specs
      ..buttonType = specs.buttonType
      ..buttonNo = specs.buttonNo
      ..buttonsNum = specs.buttonsNum
      ..comCabakType = specs.comCabakType
      ..neckType = specs.neckType
      ..pocketOrWithout = specs.pocketOrWithout
      ..gabzorType = specs.gabzorType
      ..mobilePocket = specs.mobilePocket
      ..penPocket = specs.penPocket
      ..hegaziType = specs.hegaziType
      ..tipperType = specs.tipperType;

    // القطع تُنسخ كمراجع: التعديل يستبدل القطعة بموقعها ولا يمس الأصل قبل الحفظ.
    // The pieces are copied by reference: an edit replaces one in place and leaves the
    // original untouched until the model is saved.
    copy.pieces.addAll(pieces);

    return copy;
  }

  /// أخطاء المقاسات: الحقل الإلزامي الناقص أو القيمة خارج الحدود — نص الخطأ الأول أو null.
  /// The measurement errors: a missing mandatory field or an out-of-bounds value — the
  /// first error text, or null.
  String? measurementsError(String Function(String key) labelOf) {
    for (final field in const ['l1', 'l5']) {
      if (measurements.valueOf(field) == null) {
        return '${labelOf(field)} مطلوب';
      }
    }

    for (final field in TailoringMeasurementsDraft.fields) {
      final error = tailoringMeasureError(field, measurements.valueOf(field));

      if (error != null) return '${labelOf(field)} $error';
    }

    return null;
  }

  /// خطأ حدود المقاسات المدخلة فقط — بلا فحص الإلزامي (للموديل المؤجَّل).
  /// Only the bounds of the typed measurements — no mandatory check (deferred models).
  String? measurementsBoundsError(String Function(String key) labelOf) {
    for (final field in TailoringMeasurementsDraft.fields) {
      final error = tailoringMeasureError(field, measurements.valueOf(field));

      if (error != null) return '${labelOf(field)} $error';
    }

    return null;
  }

  /// الطول والعرض موجودان معاً — شرط الاقتباس / both length and width — the quote's need.
  bool get hasCoreMeasurements =>
      measurements.valueOf('l1') != null && measurements.valueOf('l5') != null;

  /// مدخلات الاقتباس التي تتغير بتعديل المقاسات والمواصفات — تُقارن قبل وبعد الحفظ.
  /// The quote inputs that change with measurements and specs — compared before and
  /// after saving the model.
  String get quoteKey => [
    family,
    measurements.valueOf('l1'),
    measurements.valueOf('l2'),
    measurements.valueOf('l3'),
    measurements.valueOf('l5'),
    measurements.valueOf('l8'),
    specs.comCabakType,
    specs.pocketOrWithout,
  ].join('|');

  /// حملة اقتباس قطعة من الموديل — نفس الحمولة التي ترسلها نافذة اختيار القماش.
  /// A piece's quote payload from the model — the same one the fabric window sends.
  Map<String, dynamic> quotePayloadFor(TailoringPieceDraft piece) => {
    'shape_style_no': family ?? 1,
    'l1': measurements.valueOf('l1'),
    if (measurements.valueOf('l2') != null) 'l2': measurements.valueOf('l2'),
    if (measurements.valueOf('l3') != null) 'l3': measurements.valueOf('l3'),
    'l5': measurements.valueOf('l5'),
    if (measurements.valueOf('l8') != null) 'l8': measurements.valueOf('l8'),
    if (specs.comCabakType != null) 'com_cabak_type': specs.comCabakType,
    if (specs.pocketOrWithout != null)
      'pocket_or_without': specs.pocketOrWithout,
    'cloth_type': piece.clothType.split('/').first,
    'sanf_no': piece.sanfNo,
    'sanf_dno': piece.sanfDno,
    'from_store': piece.fromStore,
    'qty': 1,
  };

  void dispose() {
    for (final c in measurements.controllers.values) {
      c.dispose();
    }
  }

  /// تحميل موديل سابق داخل المسودة — بلا أقمشة (تُختار من جديد).
  /// Load a previous model into the draft — no fabrics (picked fresh).
  void loadFromPrevious(
    TailoringPreviousModelDetail d,
    TailoringCreateReference reference,
  ) {
    family = d.family;
    beneficiary = d.beneficiary ?? '';
    notes = d.notes ?? '';

    final controllers = measurements.controllers;
    measurements.autoFilled.clear();
    d.measurements.forEach((k, v) {
      final field = k.toLowerCase();
      if (TailoringMeasurementsDraft.fields.contains(field)) {
        // الحقول ذات القيم فقط تُحمَّل — الخالي والصفر يبقيان فارغين ولا يظهرا 0:
        // حدود المقاسات المعتمدة لا تقبل صفراً أصلاً، فالصفر المخزن = لا قيمة
        // (طلب المستخدم الحرفي).
        // Only fields carrying a value load — blank and zero both stay empty and
        // never appear as 0: the accepted measurement bounds never allow zero, so a
        // stored 0 means no value (literal request).
        final hasValue = v != null && v != 0;
        controllers[field]?.text = hasValue ? _numText(v) : '';
        if (hasValue && field != 'l1' && field != 'l5') {
          measurements.autoFilled.add(field);
        }
      }
    });

    d.specs.forEach((k, v) {
      switch (k) {
        case 'button_type':
          specs.buttonType = v;
        case 'button_no':
          specs.buttonNo = v;
        case 'buttons_num':
          specs.buttonsNum = v == null ? null : int.tryParse(v);
        case 'com_cabak_type':
          specs.comCabakType = v;
        case 'neck_type':
          specs.neckType = v;
        case 'pocket_or_without':
          specs.pocketOrWithout = v;
        case 'gabzor_type':
          specs.gabzorType = v;
        case 'mobile_pocket':
          specs.mobilePocket = v;
        case 'pen_pocket':
          specs.penPocket = v;
        case 'hegazi_type':
          specs.hegaziType = v;
        case 'tipper_type':
          specs.tipperType = v;
      }
    });

    // بلا تعبئة تلقائية من اقتراحات الخادم — قيم المقاس السابق كما هي حرفياً
    // (طلب المستخدم الحرفي: لا تعبئة تلقائية للمواصفات).
    // No auto-fill from the server suggestions — the previous model's values land as-is.
  }

  static String _numText(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(2);

  Map<String, dynamic> toMeasurementsJson() {
    final out = <String, dynamic>{};
    for (final field in TailoringMeasurementsDraft.fields) {
      final v = measurements.valueOf(field);
      if (v != null) out[field] = v;
    }
    return out;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// حمولة الكتابة / the write payload
// ─────────────────────────────────────────────────────────────────────────────

/// نتيجة الحفظ كما يعيدها الخادم / the save result as the server returns it.
class TailoringCreateResult {
  final int billNo;
  final int year;
  final int? manualBillNo;
  final int? ohid;
  final int? entryNo;
  final double total;
  final double paid;
  final double remaining;
  final int piecesCount;
  final bool customerCreated;

  /// هل أعادها الخادم كنتيجة طلب مكرر محفوظ مسبقاً؟
  /// Whether the server returned this as an already-committed duplicate request.
  final bool duplicate;

  const TailoringCreateResult({
    required this.billNo,
    required this.year,
    this.manualBillNo,
    this.ohid,
    this.entryNo,
    required this.total,
    required this.paid,
    required this.remaining,
    required this.piecesCount,
    required this.customerCreated,
    this.duplicate = false,
  });

  factory TailoringCreateResult.fromJson(
    Map<String, dynamic> json, {
    bool duplicate = false,
  }) {
    return TailoringCreateResult(
      billNo: tailoringInt(json, 'bill_no') ?? 0,
      year: tailoringInt(json, 'year') ?? 0,
      manualBillNo: tailoringInt(json, 'manual_bill_no'),
      ohid: tailoringInt(json, 'ohid'),
      entryNo: tailoringInt(json, 'entry_no'),
      total: tailoringDouble(json, 'total') ?? 0,
      paid: tailoringDouble(json, 'paid') ?? 0,
      remaining: tailoringDouble(json, 'remaining') ?? 0,
      piecesCount: tailoringInt(json, 'pieces_count') ?? 0,
      customerCreated:
          json['customer_created'] == true ||
          (tailoringInt(json, 'customer_created') ?? 0) == 1,
      duplicate: duplicate || json['duplicate'] == true,
    );
  }
}

/// نتيجة الاستعلام عن حالة حفظ فاتورة بمعرّف الطلب (`GET /tailoring/create/bills/status/{id}`).
/// The save-status query result for a client request id.
class TailoringBillSaveStatus {
  final bool committed;
  final TailoringCreateResult? result;

  const TailoringBillSaveStatus({required this.committed, this.result});

  factory TailoringBillSaveStatus.fromJson(Map<String, dynamic> json) {
    final committed = json['committed'] == true;
    final rawData = json['data'];
    return TailoringBillSaveStatus(
      committed: committed,
      result:
          committed && rawData is Map
              ? TailoringCreateResult.fromJson(
                Map<String, dynamic>.from(rawData),
                duplicate: true,
              )
              : null,
    );
  }
}

/// استثناء إنشاء التفصيل مع أخطاء الحقول وحالة HTTP وتصنيف خطأ الشبكة الغامض.
/// The creation exception with field errors, HTTP status, and ambiguous-network classification.
class TailoringCreateException implements Exception {
  final String message;
  final Map<String, dynamic> errors;
  final int? statusCode;

  /// خطأ شبكة غامض أثناء الحفظ (مهلة أو انقطاع): لا نعلم هل التزم الخادم أم لا —
  /// يُمنع إعادة الحفظ حتى تعود نقطة الحالة بجواب قاطع.
  /// Ambiguous network failure during save (timeout or drop): the server may have
  /// committed — resending is blocked until the status endpoint answers.
  final bool isAmbiguousNetworkError;

  const TailoringCreateException(
    this.message, {
    this.errors = const {},
    this.statusCode,
    this.isAmbiguousNetworkError = false,
  });

  bool get isValidationError => statusCode == 422;
  bool get isForbidden => statusCode == 403;
  bool get isServerError => statusCode != null && statusCode! >= 500;

  String get displayMessage => message;

  @override
  String toString() => message;
}

/// توليد معرّف طلب فريد (UUID v4) لكل فاتورة تفصيل — بدون أي حزمة خارجية.
/// Generates a unique per-bill request id (UUID v4) without any external package.
String generateTailoringClientRequestId() {
  final rng = Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // variant RFC 4122

  String hex(int start, int end) =>
      bytes
          .sublist(start, end)
          .map((b) => b.toRadixString(16).padLeft(2, '0'))
          .join();

  return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
}
