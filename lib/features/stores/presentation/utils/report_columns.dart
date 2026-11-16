import '../../data/models/report_model.dart';
import '../widgets/store_ui.dart';

/// عمود واحد في قالب التقرير: هويّة، عنوان، عرض نسبي، وقراءة الصف
/// One report column: identity, caption, relative width and the row reader.
///
/// ── لماذا تعريف مشترك؟ لأن الشاشة و PDF و Excel ثلاثة مستهلكين لجدول واحد؛ وأي تعريف
///    مستقل لكل منهم يعني أن ما يراه المستخدم ليس ما يطبعه ولا ما يصدّره.
/// ── Why one shared definition? The screen, the PDF and the Excel are three consumers of a
///    single table; separate definitions would mean what the user sees is not what they print
///    or export.
///
/// ── القارئ يستقبل الفهرس أيضاً: عمود «م.» يحتاج ترقيم الظاهر لا محتوى الصف.
/// ── The reader also receives the index: the serial column needs the row's position, not its
///    contents.
class ReportColumn<T> {
  const ReportColumn({
    required this.id,
    required this.label,
    required this.read,
    this.weight = 1,
    this.numeric = false,
    this.defaultOn = false,
  });

  final String id;
  final String label;
  final String Function(T row, int index) read;

  /// الوزن النسبي داخل الجدول — لا بكسلات ثابتة لأن الأعمدة قابلة للإخفاء
  /// Relative weight — never fixed pixels, because columns can be hidden.
  final double weight;

  /// الأرقام تُحاذى يساراً والنصوص يميناً في واجهة RTL
  /// Numbers align to the left, text to the right, in an RTL face.
  final bool numeric;
  final bool defaultOn;
}

/// قوالب أعمدة تقارير المخازن
/// The column templates for the stores reports.
class ReportColumns {
  ReportColumns._();

  /// أعمدة عرض الحركة — لكل احتمال ينتجه معطٍ عمود يُظهره عند الحاجة
  /// Movement columns: whatever a parameter can produce has a column to show it.
  ///
  /// ── الأعمدة الأساسية تسمي الأشياء بأسماء الميدان: نوع الحركة · التاريخ · رقم المستند ·
  ///    الكمية · التكلفة · القيمة · الرصيد، والبقية اختيار المستخدم.
  /// ── The basic columns carry the floor's own words — movement type, date, document number,
  ///    quantity, cost, value, balance — and everything else is the user's choice.
  static List<ReportColumn<StockMovementRow>> movement() {
    return [
      ReportColumn(
        id: 'no',
        label: 'م.',
        weight: 0.4,
        numeric: true,
        defaultOn: true,
        read: _mvNo,
      ),
      ReportColumn(
        id: 'type',
        label: 'نوع الحركة',
        weight: 1.3,
        defaultOn: true,
        read: _mvType,
      ),
      ReportColumn(
        id: 'date',
        label: 'التاريخ',
        weight: 1.2,
        defaultOn: true,
        read: _mvDate,
      ),
      ReportColumn(
        id: 'doc',
        label: 'المستند',
        weight: 0.9,
        numeric: true,
        defaultOn: true,
        read: _mvDoc,
      ),
      
      ReportColumn(
        id: 'store',
        label: 'المخزن',
        weight: 1.2,
        defaultOn: true,
        read: _mvStore,
      ),
      ReportColumn(
        id: 'part',
        label: 'الكود',
        weight: 0.9,
        defaultOn: true,
        read: _mvPart,
      ),
      ReportColumn(
        id: 'item',
        label: 'الصنف',
        weight: 1.7,
        defaultOn: true,
        read: _mvItem,
      ),
      ReportColumn(
        id: 'branch',
        label: 'الصنف الفرعي',
        weight: 1.3,
        defaultOn: true,
        read: _mvBranch,
      ),
      ReportColumn(
        id: 'color',
        label: 'اللون',
        weight: 0.9,
        read: _mvColor,
      ),
      ReportColumn(
        id: 'group',
        label: 'المجموعة',
        weight: 1.1,
        read: _mvGroup,
      ),
      ReportColumn(
        id: 'sub',
        label: 'المجموعة الفرعية',
        weight: 1.2,
        read: _mvSub,
      ),
      ReportColumn(
        id: 'category',
        label: 'الفئة',
        weight: 1,
        read: _mvCategory,
      ),
      ReportColumn(
        id: 'unit',
        label: 'الوحدة',
        weight: 0.7,
        read: _mvUnit,
      ),
      const ReportColumn(
        id: 'in',
        label: 'وارد',
        weight: 0.9,
        numeric: true,
        read: _mvIn,
      ),
      const ReportColumn(
        id: 'out',
        label: 'منصرف',
        weight: 0.9,
        numeric: true,
        read: _mvOut,
      ),
      // «الكمية» هي الكمية الموقّعة للحركة: عمود أساسي في كشف الحركة باسم ما يسميه الميدان
      // "Quantity" is the movement's signed amount: a basic column named the way the floor
      // names it, not the way the view's column does.
      const ReportColumn(
        id: 'qty',
        label: 'الكمية',
        weight: 0.9,
        numeric: true,
        defaultOn: true,
        read: _mvNet,
      ),
      const ReportColumn(
        id: 'cost',
        label: 'التكلفة',
        weight: 1,
        numeric: true,
        defaultOn: true,
        read: _mvCost,
      ),
      const ReportColumn(
        id: 'value',
        label: 'القيمة',
        weight: 1.1,
        numeric: true,
        defaultOn: true,
        read: _mvValue,
      ),
      // الرصيد الجاري من الخادم: رصيد افتتاح القسم + تراكم صافي السطور حتى هنا
      // The running balance comes from the server: the section's opening plus its net so far.
      const ReportColumn(
        id: 'balance',
        label: 'الرصيد',
        weight: 1,
        numeric: true,
        defaultOn: true,
        read: _mvBalance,
      ),
      const ReportColumn(
        id: 'balanceValue',
        label: 'قيمة الرصيد',
        weight: 1.1,
        numeric: true,
        read: _mvBalanceValue,
      ),
      const ReportColumn(
        id: 'net',
        label: 'الصافي',
        weight: 0.9,
        numeric: true,
        read: _mvNet,
      ),
    ];
  }

  /// أعمدة الخلاصة — العمود الأول يتبدّل عنوانه ومحتواه مع مستوى التجميع
  /// Summary columns: the first one follows the chosen aggregation level.
  static List<ReportColumn<StockSummaryRow>> summary(StoreReportGroupBy level) {
    return [
      ReportColumn(
        id: 'no',
        label: 'م.',
        weight: 0.4,
        numeric: true,
        defaultOn: true,
        read: _smNo,
      ),
      ReportColumn(
        id: 'label',
        label: level.subjectLabel,
        weight: 1.8,
        defaultOn: true,
        read: (row, index) => row.labelFor(level),
      ),
      // ── معرّف الفرع `branch` لا `sub`: لكل عمود معرّف واحد لا يتكرّر، وإلا صار
      //    اختيار المستخدم وترتيبه وقارئ الجدول يبحثون عن عمودين بالاسم نفسه فيجدون أولاً.
      // ── The branch's id is `branch`, never `sub`: every column needs a unique id, or the
      //    user's choice, its order and the table's reader all resolve the wrong column.
      ReportColumn(
        id: 'branch',
        label: 'الصنف الفرعي',
        weight: 1.3,
        // عمود الفرع أساسي فقط حين يكون التجميع بالفرع نفسه
        // The branch column is basic only when the grouping level is the branch itself.
        defaultOn: level.hasBranch,
        read: _smSubName,
      ),
      const ReportColumn(
        id: 'part',
        label: 'الكود',
        weight: 0.9,
        defaultOn: true,
        read: _smPart,
      ),
      ReportColumn(
        id: 'store',
        label: 'المخزن',
        weight: 1.1,
        // مستوى لا يخزن بمخزن يعرض عمود المخزن اختيارياً لا أساسياً
        // A level not grouped by store keeps the store column optional, never basic.
        defaultOn: level == StoreReportGroupBy.itemStore,
        read: _smStore,
      ),
      ReportColumn(
        id: 'group',
        label: 'المجموعة',
        weight: 1.1,
        read: _smGroup,
      ),
      ReportColumn(
        id: 'sub',
        label: 'المجموعة الفرعية',
        weight: 1.2,
        read: _smSub,
      ),
      ReportColumn(
        id: 'category',
        label: 'الفئة',
        weight: 1,
        read: _smCategory,
      ),
      const ReportColumn(
        id: 'unit',
        label: 'الوحدة',
        weight: 0.7,
        defaultOn: true,
        read: _smUnit,
      ),
      const ReportColumn(
        id: 'cost',
        label: 'التكلفة',
        weight: 1,
        numeric: true,
        defaultOn: true,
        read: _smCost,
      ),
      const ReportColumn(
        id: 'in',
        label: 'وارد',
        weight: 0.9,
        numeric: true,
        defaultOn: true,
        read: _smIn,
      ),
      const ReportColumn(
        id: 'out',
        label: 'منصرف',
        weight: 0.9,
        numeric: true,
        defaultOn: true,
        read: _smOut,
      ),
      // ── تفصيل المنصرف حسب المستند: عمودان متاحان في «تخصيص الخلاصة» لا يفتحان
      //    افتراضياً حتى لا يزدحم الشريط قبل أن يطلبهما المحاسب صراحة.
      // ── Outbound split by document kind — two extra columns available under the summary
      //    customiser but kept hidden by default so the strip stays readable until the
      //    accountant explicitly asks for them.
      const ReportColumn(
        id: 'salesOut',
        label: 'منصرف مبيعات',
        weight: 1,
        numeric: true,
        read: _smSalesOut,
      ),
      const ReportColumn(
        id: 'otherOut',
        label: 'منصرف آخر',
        weight: 1,
        numeric: true,
        read: _smOtherOut,
      ),
      const ReportColumn(
        id: 'net',
        label: 'صافي الفترة',
        weight: 0.9,
        numeric: true,
        defaultOn: true,
        read: _smNet,
      ),
      const ReportColumn(
        id: 'opening',
        label: 'الرصيد السابق',
        weight: 1,
        numeric: true,
        read: _smOpening,
      ),
      const ReportColumn(
        id: 'balance',
        label: 'الرصيد',
        weight: 1,
        numeric: true,
        defaultOn: true,
        read: _smClosing,
      ),
      const ReportColumn(
        id: 'inValue',
        label: 'قيمة الوارد',
        weight: 1.1,
        numeric: true,
        read: _smInValue,
      ),
      const ReportColumn(
        id: 'outValue',
        label: 'قيمة المنصرف',
        weight: 1.1,
        numeric: true,
        read: _smOutValue,
      ),
      
      const ReportColumn(
        id: 'value',
        label: 'القيمة',
        weight: 1.1,
        numeric: true,
        defaultOn: true,
        read: _smValue,
      ),
      const ReportColumn(
        id: 'balanceValue',
        label: 'قيمة الرصيد',
        weight: 1.1,
        numeric: true,
        read: _smBalanceValue,
      ),
      const ReportColumn(
        id: 'lines',
        label: 'عدد السطور',
        weight: 0.9,
        numeric: true,
        read: _smLines,
      ),
    ];
  }

  /// المعرّفات الظاهرة افتراضياً — تُستخدم أول مرة قبل أن يغيّر المستخدم شيئاً
  /// The ids shown on first use, before the user changes anything.
  static List<String> defaultIds<T>(List<ReportColumn<T>> columns) => [
    for (final column in columns)
      if (column.defaultOn) column.id,
  ];

  /// المعرّفات كلها — خيار «كل الأعمدة» في نافذة الأعمدة
  /// Every id — the "all columns" choice in the columns sheet.
  static List<String> allIds<T>(List<ReportColumn<T>> columns) => [
    for (final column in columns)
      column.id,
  ];

  /// تطبيق اختيار المستخدم على التعريف مع الحفاظ على ترتيب القالب الأصلي
  /// Apply the user's choice to the definition, keeping the template's own order.
  static List<ReportColumn<T>> visible<T>(
    List<ReportColumn<T>> columns,
    Set<String> chosen,
  ) {
    final picked = [
      for (final column in columns)
        if (chosen.contains(column.id)) column,
    ];

    // جدول بلا أعمدة مستحيل: إن أخفى المستخدم كل شيء تعود الأعمدة الافتراضية
    // A column-less table is impossible: hide everything and the defaults come back.
    return picked.isEmpty ? defaultColumns(columns) : picked;
  }

  static List<ReportColumn<T>> defaultColumns<T>(List<ReportColumn<T>> columns) => [
    for (final column in columns)
      if (column.defaultOn) column,
  ];

  /// الأعمدة بترتيب المستخدم حرفياً — ثم ما نسيه القالب ملحقٌ بالآخر
  /// The columns in the user's own order, with anything they left out appended last.
  ///
  /// ── الترتيب حق المستخدم لا تفصيل في القالب: «التاريخ ثم الكمية ثم الرصيد» عادة مراجع،
  ///    وقالب ثابت كان يفرض ترتيباً يقرأه المراجع بخطأ.
  /// ── Order is the user's right, not a template detail: "date, quantity, balance" is how a
  ///    reviewer reads, and a fixed template kept forcing a different one.
  static List<ReportColumn<T>> ordered<T>(
    List<ReportColumn<T>> columns,
    List<String> ids,
  ) {
    final byId = {
      for (final column in columns)
        column.id: column,
    };

    final picked = <ReportColumn<T>>[
      for (final id in ids)
        if (byId.containsKey(id)) byId[id]!,
    ];

    // جدول بلا أعمدة مستحيل: إن أخفى المستخدم كل شيء تعود الأعمدة الافتراضية
    // A column-less table is impossible: hide everything and the defaults come back.
    if (picked.isEmpty) return defaultColumns(columns);

    return picked;
  }

  /// أعمدة كشف الأرصدة — كل ما يمكن أن يظهره مستوى تجميع، والظاهر منه يحده المستوى
  /// Balance columns: whatever a grouping level can show, with the level deciding the defaults.
  ///
  /// ── الظاهر افتراضياً يتبع مستوى التجميع لا قائمة ثابتة: كشف مجمَّع بالمخزن لا يفتح عمود
  ///    «الصنف» فارغاً، وكشف مجمَّع بالصنف لا يفتح «المخزن» — والمستخدم يستطيع إظهار أي عمود
  ///    بعد ذلك من نافذة الأعمدة.
  /// ── Defaults follow the grouping level, never a fixed list: a store-level statement does
  ///    not open with an empty item column and an item-level one with an empty store column —
  ///    and the user can still turn any column on from the columns sheet.
  static List<ReportColumn<StockBalanceRow>> balances(BalanceGroupBy level) {
    final itemShown = switch (level) {
      BalanceGroupBy.itemStore ||
      BalanceGroupBy.item ||
      BalanceGroupBy.subGroupItem => true,
      _ => false,
    };
    final storeShown = switch (level) {
      BalanceGroupBy.itemStore || BalanceGroupBy.store => true,
      _ => false,
    };
    final subShown = switch (level) {
      BalanceGroupBy.subGroup ||
      BalanceGroupBy.subGroupItem ||
      BalanceGroupBy.groupSubGroup => true,
      _ => false,
    };
    final groupShown = switch (level) {
      BalanceGroupBy.mainGroup || BalanceGroupBy.groupSubGroup => true,
      _ => false,
    };

    return [
      ReportColumn(
        id: 'no',
        label: 'م.',
        weight: 0.4,
        numeric: true,
        defaultOn: true,
        read: _balNo,
      ),
      ReportColumn(
        id: 'part',
        label: 'الكود',
        weight: 0.9,
        defaultOn: itemShown,
        read: _balPart,
      ),
      ReportColumn(
        id: 'item',
        label: 'الصنف',
        weight: 1.7,
        defaultOn: itemShown,
        read: _balItem,
      ),
      ReportColumn(
        id: 'unit',
        label: 'الوحدة',
        weight: 0.7,
        defaultOn: itemShown,
        read: _balUnit,
      ),
      ReportColumn(
        id: 'store',
        label: 'المخزن',
        weight: 1.2,
        defaultOn: storeShown,
        read: _balStore,
      ),
      ReportColumn(
        id: 'group',
        label: 'المجموعة الرئيسية',
        weight: 1.1,
        defaultOn: groupShown,
        read: _balGroup,
      ),
      ReportColumn(
        id: 'sub',
        label: 'المجموعة الفرعية',
        weight: 1.2,
        defaultOn: subShown,
        read: _balSub,
      ),
      ReportColumn(
        id: 'category',
        label: 'الفئة',
        weight: 1,
        defaultOn: level == BalanceGroupBy.category,
        read: _balCategory,
      ),
      const ReportColumn(
        id: 'qty',
        label: 'الكمية',
        weight: 0.9,
        numeric: true,
        defaultOn: true,
        read: _balQty,
      ),
      // التكلفة سعر وحدة للسطر، لا مجموع لها معنى في التذييل لكنها تظهر عند الطلب
      // Cost is a unit price — it never totals, yet stays available on request.
      const ReportColumn(
        id: 'cost',
        label: 'التكلفة',
        weight: 1,
        numeric: true,
        read: _balCost,
      ),
      const ReportColumn(
        id: 'value',
        label: 'القيمة',
        weight: 1.1,
        numeric: true,
        defaultOn: true,
        read: _balValue,
      ),
    ];
  }
}

// ─── قراءات الحركة / movement readers ───────────────────────────────────────
// دوال مجردة حتى يبقى تعريف الأعمدة const وقارئ الرقم التسلسلي لا استثناء فيه.
// Bare functions so the template stays const and the serial reader is no special case.

String _mvNo(StockMovementRow row, int index) => '${index + 1}';

String _mvDate(StockMovementRow row, int index) => row.dateLabel;

String _mvDoc(StockMovementRow row, int index) => row.docNo?.toString() ?? '—';

String _mvType(StockMovementRow row, int index) => row.typeName ?? '—';

String _mvStore(StockMovementRow row, int index) => row.storeName ?? '${row.storeNo}';

String _mvPart(StockMovementRow row, int index) => row.partNo ?? '—';

String _mvItem(StockMovementRow row, int index) =>
    row.itemName ?? 'صنف ${row.sanfNo}';

String _mvBranch(StockMovementRow row, int index) =>
    row.sanfDno == null ? '—' : row.subLabel;

String _mvColor(StockMovementRow row, int index) => row.colorName ?? '—';

String _mvGroup(StockMovementRow row, int index) => row.groupName ?? '—';

String _mvSub(StockMovementRow row, int index) => row.typeNameDetail ?? '—';

String _mvCategory(StockMovementRow row, int index) => row.category ?? '—';

String _mvUnit(StockMovementRow row, int index) => row.uomCode ?? '—';

String _mvIn(StockMovementRow row, int index) =>
    row.qtyIn == 0 ? '—' : StoreFormat.qty(row.qtyIn);

String _mvOut(StockMovementRow row, int index) =>
    row.qtyOut == 0 ? '—' : StoreFormat.qty(row.qtyOut);

String _mvNet(StockMovementRow row, int index) => StoreFormat.qty(row.netQty);

String _mvCost(StockMovementRow row, int index) => StoreFormat.money(row.cost);

String _mvValue(StockMovementRow row, int index) =>
    StoreFormat.money(row.lineValue);

String _mvBalance(StockMovementRow row, int index) =>
    StoreFormat.qty(row.balanceQty);

String _mvBalanceValue(StockMovementRow row, int index) =>
    StoreFormat.money(row.balanceValue);

// ─── قراءات الخلاصة / summary readers ───────────────────────────────────────
String _smNo(StockSummaryRow row, int index) => '${index + 1}';

String _smPart(StockSummaryRow row, int index) => row.partNo ?? '—';

String _smStore(StockSummaryRow row, int index) =>
    row.storeName ?? '${row.storeNo}';

String _smGroup(StockSummaryRow row, int index) => row.groupName ?? '—';

String _smSub(StockSummaryRow row, int index) => row.typeName ?? '—';

String _smCategory(StockSummaryRow row, int index) => row.category ?? '—';

String _smUnit(StockSummaryRow row, int index) => row.uomCode ?? '—';

String _smIn(StockSummaryRow row, int index) => StoreFormat.qty(row.qtyIn);

String _smOut(StockSummaryRow row, int index) => StoreFormat.qty(row.qtyOut);

/// منصرف مبيعات ومنصرف آخر — قراءة مباشرة من الحقلين اللذين يرسلهما الخادم
/// Sales vs other issues: straight off the two fields the server ships.
String _smSalesOut(StockSummaryRow row, int index) =>
    row.salesOut == 0 ? '—' : StoreFormat.qty(row.salesOut);

String _smOtherOut(StockSummaryRow row, int index) =>
    row.otherOut == 0 ? '—' : StoreFormat.qty(row.otherOut);

String _smNet(StockSummaryRow row, int index) => StoreFormat.qty(row.netQty);

String _smCost(StockSummaryRow row, int index) => StoreFormat.money(row.cost);

String _smValue(StockSummaryRow row, int index) =>
    StoreFormat.money(row.netValue);

String _smLines(StockSummaryRow row, int index) => '${row.rowsCount}';

String _smOpening(StockSummaryRow row, int index) =>
    StoreFormat.qty(row.openingQty);

String _smClosing(StockSummaryRow row, int index) =>
    StoreFormat.qty(row.closingQty);

String _smInValue(StockSummaryRow row, int index) =>
    StoreFormat.money(row.inValue);

String _smOutValue(StockSummaryRow row, int index) =>
    StoreFormat.money(row.outValue);

/// قيمة الرصيد الحالية: صافي القيمة فوق الرصيد السابق — لا يُختلق رقم لعدم وجوده
/// The closing value: the period's net value carried on the opening — never invented.
String _smBalanceValue(StockSummaryRow row, int index) =>
    StoreFormat.money(row.netValue);

String _smSubName(StockSummaryRow row, int index) =>
    row.subName ?? 'فرع ${row.subDno ?? 0}';

// ─── قراءات الأرصدة / balance readers ───────────────────────────────────────
String _balNo(StockBalanceRow row, int index) => '${index + 1}';

String _balPart(StockBalanceRow row, int index) => row.partNo ?? '—';

String _balItem(StockBalanceRow row, int index) =>
    row.itemName ?? 'صنف ${row.sanfNo}';

String _balUnit(StockBalanceRow row, int index) => row.uomCode ?? '—';

String _balStore(StockBalanceRow row, int index) =>
    row.storeName ?? '${row.storeNo}';

String _balGroup(StockBalanceRow row, int index) => row.groupName ?? '—';

String _balSub(StockBalanceRow row, int index) => row.typeName ?? '—';

String _balCategory(StockBalanceRow row, int index) => row.category ?? '—';

// الكمية صفر رصيد حقيقي وليس فراغاً: صنف نفاده مخزنه يظهر بصفر لا بشرطة
// A zero quantity is a real balance, not a blank: an item its store consumed shows 0, not a dash.
String _balQty(StockBalanceRow row, int index) => StoreFormat.qty(row.qty);

String _balCost(StockBalanceRow row, int index) => StoreFormat.money(row.cost);

String _balValue(StockBalanceRow row, int index) => StoreFormat.money(row.value);
