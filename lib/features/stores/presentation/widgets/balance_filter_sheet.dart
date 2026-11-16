import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/report_model.dart';
import '../../data/models/store_reference.dart';
import '../utils/report_columns.dart';
import '../widgets/store_ui.dart';
import 'multi_select_field.dart';

/// نتيجة نافذة معطيات الأرصدة: الفلتر مع معرّفات الحقول المعروضه
/// The balances parameters sheet's result: the filter plus the chosen visible columns.
///
/// ── الحقول المعروضه تخرج من النافذة لا من زرّ جانبيّ: المستخدم يحدّد ما يُعرضه الكشف
///    في خطوة واحدة مع بقية المعطيات، ولا يحتاج زراً آخر بعد العرض.
/// ── Visible fields leave with the sheet, not from a side button: the user picks what the
///    statement shows in one step with the rest of the parameters, never a second button
///    after the fact.
///
/// ── `columnIds` قابلة للفراغ عمداً: الفراغ يعني «أساسيات مستوى التجميع كما هي»، فتبقى
///    النافذة صامتة عن اختيار لم يمسّه المستخدم ولا تعيد ضبطه خلف ظهره.
/// ── `columnIds` is deliberately nullable: null means "the grouping level's own basics",
///    so the sheet stays silent about a choice the user never touched instead of resetting
///    it behind their back.
class BalanceSheetResult {
  const BalanceSheetResult({required this.filter, this.columnIds});

  final BalanceFilter filter;

  /// معرّفات الأعمدة الظاهرة بترتيبها، أو `null` لأساسيات المستوى
  /// The visible column ids in order, or `null` for the level's basics.
  final List<String>? columnIds;
}

/// نافذة معطيات كشف الأرصدة
/// The balance statement's parameters sheet.
///
/// ── كل حقل متعدّد الاختيار أو يحمل «لاشي»: «لاشي» ليست غياب اختيار بل قرار صريح بأن هذا
///    البُعد لا يقيّد الكشف، فتُسقط من الاستعلام ولا تُرسل كقيمة وهمية.
/// ── Every field is multi-valued or carries an explicit "None". "None" is not a missing
///    choice but a decision that the dimension must not constrain the statement, so it is
///    dropped from the query instead of sent as a phantom value.
///
/// ── التاريخ المرجعي رقائق جاهزة لا تقويم مفتوح: «ما كان الرصيد نهاية الشهر الماضي؟» سؤال
///    واحد بلا تقويم، و«تاريخ مخصص» وحده يفتح المنتقي.
/// ── The as-of date is ready-made chips, not an open calendar: "what did I hold at the end of
///    last month?" is one tap; only "custom date" opens the picker.
class BalanceFilterSheet extends StatefulWidget {
  const BalanceFilterSheet({
    super.key,
    required this.initial,
    required this.reference,
    this.initialColumnIds,
  });

  final BalanceFilter initial;
  final StoreReference reference;

  /// ترتيب الأعمدة الوارث من الشاشة — `null` يعني أساسيات المستوى
  /// The column order inherited from the screen — null means the level's basics.
  final List<String>? initialColumnIds;

  /// يفتح النافذة ويعيد المعطيات الجديدة مع الحقول المعروضه، أو `null` عند الإلغاء
  /// Opens the sheet and returns the new parameters with the visible fields,
  /// or `null` when cancelled.
  static Future<BalanceSheetResult?> show(
    BuildContext context, {
    required BalanceFilter initial,
    required StoreReference reference,
    List<String>? initialColumnIds,
  }) {
    return showModalBottomSheet<BalanceSheetResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => BalanceFilterSheet(
        initial: initial,
        reference: reference,
        initialColumnIds: initialColumnIds,
      ),
    );
  }

  @override
  State<BalanceFilterSheet> createState() => _BalanceFilterSheetState();
}

class _BalanceFilterSheetState extends State<BalanceFilterSheet> {
  /// نص «لاشي» الموحّد — يظهر على وجه الحقل بدل فراغ يُقرأ كنسيان
  /// The single "None" caption — shown on the field face instead of a blank that reads as an
  /// oversight.
  static const String _none = 'لاشي';

  late BalanceAsOf _asOf = widget.initial.asOf;
  late DateTime? _customAsOf = widget.initial.customAsOf;
  late List<int> _storeNos = [...widget.initial.storeNos];
  late List<int> _groupNos = [...widget.initial.groupNos];
  late List<int> _itemTypeNos = [...widget.initial.itemTypeNos];
  late int? _catNo = widget.initial.catNo;
  late BalanceClass _only = widget.initial.only;
  late BalanceGroupBy _groupBy = widget.initial.groupBy;
  late BalanceSort _sort = widget.initial.sort;
  late bool _sortDescending = widget.initial.sortDescending;

  /// الحقول المعروضه المختارة — `null` حتى يلمسها المستخدم فتُعرض أساسيات المستوى
  /// The chosen visible fields — null until touched, then the level's basics show.
  late List<String>? _columnIds = widget.initialColumnIds == null
      ? null
      : [...widget.initialColumnIds!];

  late final TextEditingController _search = TextEditingController(
    text: widget.initial.search,
  );

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  // ─────────────────── معطيات الحقول من حزمة المراجع ───────────────────

  /// المخازن الأرشيفية تبقى قابلة للاختيار: تاريخها ما زال في القاعدة، فيُكتفى بوَسمها
  /// Archived stores stay selectable: their history is still in the database, so they are
  /// labelled rather than removed.
  List<MultiOption> get _storeOptions => [
    for (final store in widget.reference.stores)
      MultiOption(
        '${store.storeNo}',
        store.archived ? '${store.storeName} (أرشيفي)' : store.storeName,
      ),
  ];

  List<MultiOption> get _groupOptions => [
    for (final group in widget.reference.groups)
      MultiOption('${group.groupNo}', group.groupName),
  ];

  /// فروع المجموعات المختارة فقط — وإذا لم تُختر مجموعة: كل الفروع
  /// Only the sub groups of the chosen main groups — and when none is chosen, all of them.
  List<MultiOption> get _subGroupOptions => [
    for (final type in widget.reference.typesOfGroups(_groupNos))
      MultiOption('${type.typeNo}', type.typeName),
  ];

  /// خيارات الحقول المعروضه من قالب مستوى التجميع الحالي — (المعرّف، العنوان)
  /// The visible-fields options off the current level's template — (id, label).
  List<MultiOption> get _columnOptions => [
    for (final column in ReportColumns.balances(_groupBy))
      MultiOption(column.id, column.label),
  ];

  /// المحدَّد الفعلي على وجه الحقل: اختيار المستخدم أو أساسيات المستوى
  /// The selection actually shown on the field face: the user's pick or the level's basics.
  List<String> get _effectiveColumnIds =>
      _columnIds ?? ReportColumns.defaultIds(ReportColumns.balances(_groupBy));

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        14,
        10,
        14,
        MediaQuery.viewInsetsOf(context).bottom + 12,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _handle(),
          _titleRow(),
          const SizedBox(height: 10),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _asOfChips(),
                  if (_asOf == BalanceAsOf.custom) ...[
                    const SizedBox(height: 8),
                    _asOfDateField(),
                  ],
                  const SizedBox(height: 12),

                  MultiSelectField(
                    label: 'المخازن',
                    options: _storeOptions,
                    selected: _idsToText(_storeNos),
                    itemIcon: Icons.warehouse_outlined,
                    onChanged: (values) =>
                        setState(() => _storeNos = _textToIds(values)),
                  ),
                  const SizedBox(height: 10),

                  MultiSelectField(
                    label: 'المجموعة الرئيسية',
                    options: _groupOptions,
                    selected: _idsToText(_groupNos),
                    itemIcon: Icons.category_outlined,
                    onChanged: (values) => setState(() {
                      _groupNos = _textToIds(values);
                      // تغيير الآباء يُسقط ما لم يعد ابناً لهم، وإلا بقي قيدٌ خفيّ يفسد الكشف
                      // A new parent set drops sub groups that no longer belong; otherwise a
                      // hidden stale constraint would quietly corrupt the statement.
                      _itemTypeNos = _pruneSubGroups(_groupNos);
                    }),
                  ),
                  const SizedBox(height: 10),

                  MultiSelectField(
                    label: 'المجموعة الفرعية',
                    options: _subGroupOptions,
                    selected: _idsToText(_itemTypeNos),
                    itemIcon: Icons.subdirectory_arrow_right_rounded,
                    onChanged: (values) =>
                        setState(() => _itemTypeNos = _textToIds(values)),
                  ),
                  const SizedBox(height: 10),

                  _categoryField(),
                  const SizedBox(height: 12),

                  // فئة الأرصدة: قرار صريح بين ثلاثة — الكل، والموجبة، والسالبة
                  // The balance class: an explicit choice among three — all, positive, negative.
                  SegmentedButton<BalanceClass>(
                    segments: const [
                      ButtonSegment(value: BalanceClass.all, label: Text('الكل')),
                      ButtonSegment(
                        value: BalanceClass.positive,
                        label: Text('الموجبة'),
                      ),
                      ButtonSegment(
                        value: BalanceClass.negative,
                        label: Text('السالبة'),
                      ),
                    ],
                    selected: {_only},
                    onSelectionChanged: (value) =>
                        setState(() => _only = value.first),
                  ),
                  const SizedBox(height: 12),

                  _groupByField(),
                  const SizedBox(height: 10),

                  // الحقول المعروضه: أعمدة القالب نفسها تُختار داخل النافذة — جدول الكشف
                  // يُبنى بما يُختار هنا لا بما يقرره القالب وحده
                  // Visible fields: the template's own columns are picked inside the sheet —
                  // the statement's table is built from this choice, not the template alone.
                  MultiSelectField(
                    label: 'الحقول المعروضه',
                    options: _columnOptions,
                    selected: _effectiveColumnIds,
                    itemIcon: Icons.view_column_rounded,
                    // أحد عشر عموداً لا تحتاج بحثاً داخلياً
                    // Eleven columns need no in-panel search.
                    searchable: false,
                    onChanged: (values) => setState(() {
                      // الإفراغ يعود بأساسيات المستوى لا جدولاً بلا أعمدة
                      // Clearing returns to the level's basics, never a column-less table.
                      _columnIds = values.isEmpty ? null : values;
                    }),
                  ),
                  const SizedBox(height: 10),

                  _sortRow(),
                  const SizedBox(height: 10),

                  // بحث الصنف يُرسل نصاً للخادم فيرشّح بالاسم المُصلَّح والكود معاً
                  // The item search goes to the server as text, filtering by the repaired
                  // Arabic name and the code together.
                  TextField(
                    controller: _search,
                    style: const TextStyle(fontSize: 12.5),
                    decoration: InputDecoration(
                      labelText: 'بحث باسم الصنف أو الكود',
                      hintText: 'اسم الصنف أو الكود…',
                      prefixIcon: const Icon(Icons.search_rounded, size: 19),
                      isDense: true,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
              ),
            ),
          ),
          _actions(),
        ],
      ),
    );
  }

  Widget _handle() {
    return Center(
      child: Container(
        width: 42,
        height: 4,
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: AppColors.border,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }

  Widget _titleRow() {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'معطيات كشف الأرصدة',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
        // إعادة الضبط تمسح كل القيود دفعة واحدة — «الرصيد الحالي» و«لاشي» في كل حقل
        // Reset clears every constraint at once — the current balance and "None" in each field.
        TextButton(
          onPressed: _reset,
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 6),
          ),
          child: const Text(
            'لاشي / إعادة ضبط',
            style: TextStyle(fontSize: 11),
          ),
        ),
        IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close_rounded, size: 20),
        ),
      ],
    );
  }

  void _reset() {
    setState(() {
      _asOf = BalanceAsOf.none;
      _customAsOf = null;
      _storeNos = const [];
      _groupNos = const [];
      _itemTypeNos = const [];
      _catNo = null;
      _only = BalanceClass.all;
      _groupBy = BalanceGroupBy.itemStore;
      _sort = BalanceSort.item;
      _sortDescending = false;
      _columnIds = null;
      _search.clear();
    });
  }

  /// رقائق التاريخ المرجعي الجاهزة — الأكثر استخداماً أقرب إلى الإصبع
  /// The ready-made as-of chips — the commonest ask sits closest to the finger.
  Widget _asOfChips() {
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        for (final choice in BalanceAsOf.values)
          ChoiceChip(
            label: Text(choice.label, style: const TextStyle(fontSize: 11)),
            selected: _asOf == choice,
            visualDensity: VisualDensity.compact,
            onSelected: (_) => setState(() {
              _asOf = choice;

              if (choice == BalanceAsOf.custom) {
                // «مخصص» بلا تاريخ محفوظ يفتح التقويم فوراً
                // "Custom" with no saved date opens the picker at once.
                _pickCustomAsOf();
              }
            }),
          ),
      ],
    );
  }

  Future<void> _pickCustomAsOf() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _customAsOf ?? DateTime.now(),
      // التاريخ المرجعي في المستقبل بلا معنى: رصيد غدٍ لم يحدث بعد
      // A future as-of date means nothing: tomorrow's balance has not happened yet.
      firstDate: DateTime(2015),
      lastDate: DateTime.now(),
    );

    if (!mounted) return;

    setState(() {
      if (picked != null) {
        _customAsOf = picked;
        _asOf = BalanceAsOf.custom;
      } else if (_customAsOf == null) {
        // ألغى التقويم بلا تاريخ محفوظ: يعود «الرصيد الحالي» لا اختياراً معلقاً
        // Calendar cancelled with no saved date: back to the current balance, not a
        // dangling choice.
        _asOf = BalanceAsOf.none;
      }
    });
  }

  Widget _asOfDateField() {
    final value = _customAsOf;

    return InkWell(
      onTap: _pickCustomAsOf,
      child: InputDecorator(
        decoration: const InputDecoration(
          labelText: 'حتى تاريخ',
          isDense: true,
          border: OutlineInputBorder(),
        ),
        child: Text(
          value == null ? 'اختر التاريخ' : StoreFormat.date(value),
          style: const TextStyle(fontSize: 12.5),
        ),
      ),
    );
  }

  Widget _categoryField() {
    return DropdownButtonFormField<int?>(
      value: _catNo,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'الفئة',
        isDense: true,
        border: OutlineInputBorder(),
      ),
      items: [
        // «لاشي» أول خيار: بلا فئة يعني كل الفئات
        // "None" is the first choice: no category means every category.
        const DropdownMenuItem<int?>(value: null, child: Text(_none)),
        for (final category in widget.reference.categories)
          DropdownMenuItem<int?>(value: category.id, child: Text(category.name)),
      ],
      onChanged: (value) => setState(() => _catNo = value),
    );
  }

  Widget _groupByField() {
    return DropdownButtonFormField<BalanceGroupBy>(
      value: _groupBy,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'مستوى التجميع',
        isDense: true,
        border: OutlineInputBorder(),
      ),
      items: [
        for (final level in BalanceGroupBy.values)
          DropdownMenuItem(
            value: level,
            child: Text(level.label, style: const TextStyle(fontSize: 12.5)),
          ),
      ],
      onChanged: (value) => setState(() {
        _groupBy = value ?? BalanceGroupBy.itemStore;

        // مستوى جديد يعني أعمدة قالب جديدة: الاختيار المحفوظ يعود لأساسيات المستوى
        // A new level means a new template's columns: the saved choice returns to the
        // level's basics.
        _columnIds = null;
      }),
    );
  }

  /// الترتيب واتجاهه في سطر واحد — حقلان يُقرآن معاً
  /// Sort and direction on one line — two fields read together.
  Widget _sortRow() {
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: DropdownButtonFormField<BalanceSort>(
            value: _sort,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'الترتيب حسب',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            items: [
              for (final sort in BalanceSort.values)
                DropdownMenuItem(
                  value: sort,
                  child: Text(sort.label, style: const TextStyle(fontSize: 12.5)),
                ),
            ],
            onChanged: (value) =>
                setState(() => _sort = value ?? BalanceSort.item),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: DropdownButtonFormField<bool>(
            value: _sortDescending,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'الاتجاه',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem<bool>(
                value: false,
                child: Text('تصاعدي', style: TextStyle(fontSize: 12.5)),
              ),
              DropdownMenuItem<bool>(
                value: true,
                child: Text('تنازلي', style: TextStyle(fontSize: 12.5)),
              ),
            ],
            onChanged: (value) => setState(() => _sortDescending = value ?? false),
          ),
        ),
      ],
    );
  }

  Widget _actions() {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: ElevatedButton.icon(
            onPressed: _submit,
            icon: const Icon(Icons.play_arrow_rounded, size: 18),
            label: const Text('عرض الكشف'),
          ),
        ),
      ],
    );
  }

  // ─────────────────────── helpers ───────────────────────

  List<int> _pruneSubGroups(List<int> groupNos) {
    final allowed =
        widget.reference.typesOfGroups(groupNos).map((t) => t.typeNo).toSet();

    return [
      for (final typeNo in _itemTypeNos)
        if (allowed.contains(typeNo)) typeNo,
    ];
  }

  static List<String> _idsToText(List<int> ids) => [
    for (final id in ids) '$id',
  ];

  static List<int> _textToIds(List<String> values) => [
    for (final value in values)
      if (int.tryParse(value) != null) int.parse(value),
  ];

  void _submit() {
    // «مخصص» بلا تاريخ فعلي يعود «الرصيد الحالي» لا خطأً
    // "Custom" with no actual date falls back to the current balance, not an error.
    final asOf = _asOf == BalanceAsOf.custom && _customAsOf == null
        ? BalanceAsOf.none
        : _asOf;

    Navigator.pop(
      context,
      BalanceSheetResult(
        filter: BalanceFilter(
          asOf: asOf,
          customAsOf: _customAsOf,
          storeNos: _storeNos,
          groupNos: _groupNos,
          itemTypeNos: _itemTypeNos,
          catNo: _catNo,
          only: _only,
          groupBy: _groupBy,
          sort: _sort,
          sortDir: _sortDescending ? 'desc' : 'asc',
          search: _search.text.trim(),
        ),
        // الحقول المعروضه تخرج مع المعطيات — `null` حين لم يلمسها المستخدم
        // Visible fields leave with the parameters — null when the user never touched them.
        columnIds: _columnIds,
      ),
    );
  }
}
