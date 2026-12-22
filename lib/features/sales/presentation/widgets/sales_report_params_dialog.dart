import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/sales_filter_options_model.dart';
import '../providers/sales_providers.dart';

/// حوار معطيات التقرير — يُفتح عند دخول القسم قبل أي طلب، ثم تُعرض النتائج.
/// The report-parameters dialog — opens when the section is entered, before any request.
class SalesReportParamsDialog extends ConsumerStatefulWidget {
  final SalesFilterOptions options;
  final SalesReportParams? initial;

  const SalesReportParamsDialog({super.key, required this.options, this.initial});

  @override
  ConsumerState<SalesReportParamsDialog> createState() =>
      _SalesReportParamsDialogState();
}

class _SalesReportParamsDialogState
    extends ConsumerState<SalesReportParamsDialog> {
  late DateTime? _from = widget.initial?.fromDate;
  late DateTime? _to = widget.initial?.toDate;
  late final Set<int> _billTypes = {...?widget.initial?.billTypes};
  late final Set<String> _paymentStatuses = {...?widget.initial?.paymentStatuses};
  late final Set<int> _mainGroups = {...?widget.initial?.mainGroups};
  late final Set<int> _subGroups = {...?widget.initial?.subGroups};
  late final Set<int> _categories = {...?widget.initial?.categories};

  final _minCtrl = TextEditingController();
  final _maxCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _minCtrl.text = widget.initial?.minAmount?.toString() ?? '';
    _maxCtrl.text = widget.initial?.maxAmount?.toString() ?? '';
  }

  @override
  void dispose() {
    _minCtrl.dispose();
    _maxCtrl.dispose();
    super.dispose();
  }

  Future<void> _pick({required bool isFrom}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: (isFrom ? _from : _to) ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 366)),
    );
    if (picked == null) return;
    setState(() => isFrom ? _from = picked : _to = picked);
  }

  void _setQuickRange(int days) {
    final now = DateTime.now();
    setState(() {
      _to = now;
      _from = now.subtract(Duration(days: days - 1));
    });
  }

  List<SalesFilterOptionItem> _visibleSubGroups(SalesFilterOptions options) {
    if (_mainGroups.isEmpty) return options.subGroups;
    return options.subGroups
        .where((sg) => sg.groupNo != null && _mainGroups.contains(sg.groupNo))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final asyncOptions = ref.watch(salesInvoiceFilterOptionsProvider);
    final options = asyncOptions.value ?? widget.options;
    final billTypeOptions = options.billTypeOptions;
    final subGroups = _visibleSubGroups(options);

    return AlertDialog(
      title: const Text(
        'معطيات تقرير المبيعات',
        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (asyncOptions.isLoading && !asyncOptions.hasValue) ...[
                const LinearProgressIndicator(minHeight: 2.5),
                const SizedBox(height: 6),
                const Text(
                  'جارٍ تحميل خيارات الفلترة...',
                  style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
                const SizedBox(height: 10),
              ] else if (asyncOptions.hasError && !asyncOptions.hasValue) ...[
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'تعذّر تحميل خيارات المجموعات والفئات',
                        style: TextStyle(fontSize: 11, color: AppColors.error),
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          ref.invalidate(salesInvoiceFilterOptionsProvider),
                      child: const Text('إعادة المحاولة'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _quick('اليوم', () => _setQuickRange(1)),
                  _quick('7 أيام', () => _setQuickRange(7)),
                  _quick('30 يوماً', () => _setQuickRange(30)),
                  _quick('هذه السنة', () {
                    final now = DateTime.now();
                    setState(() {
                      _from = DateTime(now.year, 1, 1);
                      _to = now;
                    });
                  }),
                ],
              ),
              const SizedBox(height: 12),
              _label('النطاق الزمني'),
              Row(
                children: [
                  Expanded(
                    child: _dateField('من', _from, () => _pick(isFrom: true)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _dateField('إلى', _to, () => _pick(isFrom: false)),
                  ),
                ],
              ),
              if (billTypeOptions.isNotEmpty) ...[
                const SizedBox(height: 12),
                _label('نوع المبيعات'),
                _multiChips<int>(
                  values: [for (final o in billTypeOptions) o.id],
                  selected: _billTypes,
                  label: (id) => billTypeOptions
                      .firstWhere((o) => o.id == id)
                      .name,
                  onClear: () => setState(_billTypes.clear),
                  onToggle: (id) => setState(() {
                    if (!_billTypes.remove(id)) _billTypes.add(id);
                  }),
                ),
              ],
              const SizedBox(height: 12),
              _label('حالة السداد'),
              _multiChips<String>(
                values: [for (final f in SalesPaymentFilter.values) f.key],
                selected: _paymentStatuses,
                label: (k) => SalesPaymentFilter.fromKey(k)?.label ?? k,
                onClear: () => setState(_paymentStatuses.clear),
                onToggle: (k) => setState(() {
                  if (!_paymentStatuses.remove(k)) _paymentStatuses.add(k);
                }),
              ),
              const SizedBox(height: 12),
              _label('نطاق المبلغ (الصافي)'),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _minCtrl,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(fontSize: 13),
                      decoration: _inputDeco('من'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _maxCtrl,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(fontSize: 13),
                      decoration: _inputDeco('إلى'),
                    ),
                  ),
                ],
              ),
              if (options.mainGroups.isNotEmpty) ...[
                const SizedBox(height: 12),
                _label('مجموعة الأصناف الرئيسية'),
                _MultiSelectDropdownField(
                  title: 'مجموعة الأصناف الرئيسية',
                  options: options.mainGroups,
                  selectedIds: _mainGroups,
                  onChanged: (next) {
                    setState(() {
                      _mainGroups
                        ..clear()
                        ..addAll(next);
                      if (_mainGroups.isNotEmpty) {
                        final allowedIds =
                            _visibleSubGroups(options).map((e) => e.id).toSet();
                        _subGroups.removeWhere((id) => !allowedIds.contains(id));
                      }
                    });
                  },
                ),
              ],
              if (subGroups.isNotEmpty) ...[
                const SizedBox(height: 12),
                _label('مجموعة الأصناف الفرعية'),
                _MultiSelectDropdownField(
                  title: 'مجموعة الأصناف الفرعية',
                  options: subGroups,
                  selectedIds: _subGroups,
                  onChanged: (next) {
                    setState(() {
                      _subGroups
                        ..clear()
                        ..addAll(next);
                    });
                  },
                ),
              ],
              if (options.categories.isNotEmpty) ...[
                const SizedBox(height: 12),
                _label('فئة الأصناف'),
                _MultiSelectDropdownField(
                  title: 'فئة الأصناف',
                  options: options.categories,
                  selectedIds: _categories,
                  onChanged: (next) {
                    setState(() {
                      _categories
                        ..clear()
                        ..addAll(next);
                    });
                  },
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.pop(
            context,
            SalesReportParams(
              fromDate: _from,
              toDate: _to,
              billTypes: _billTypes.toList(),
              paymentStatuses: _paymentStatuses.toList(),
              minAmount: double.tryParse(_minCtrl.text.trim()),
              maxAmount: double.tryParse(_maxCtrl.text.trim()),
              mainGroups: _mainGroups.toList(),
              subGroups: _subGroups.toList(),
              categories: _categories.toList(),
              periodType: widget.initial?.periodType ?? 'monthly',
            ),
          ),
          icon: const Icon(Icons.query_stats_rounded, size: 18),
          label: const Text('عرض التقرير'),
        ),
      ],
    );
  }

  Widget _quick(String text, VoidCallback onTap) => ActionChip(
        label: Text(text, style: const TextStyle(fontSize: 11)),
        onPressed: onTap,
        backgroundColor: AppColors.surfaceSubtle,
        side: const BorderSide(color: AppColors.border),
        visualDensity: VisualDensity.compact,
      );

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
      );

  InputDecoration _inputDeco(String hint) => InputDecoration(
        hintText: hint,
        isDense: true,
        filled: true,
        fillColor: AppColors.surfaceSubtle,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.border),
        ),
      );

  Widget _dateField(String label, DateTime? value, VoidCallback onTap) {
    final text = value == null
        ? null
        : '${value.day.toString().padLeft(2, '0')}/'
            '${value.month.toString().padLeft(2, '0')}/${value.year}';
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surfaceSubtle,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Text(
              '$label:',
              style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                text ?? '—',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Icon(
              Icons.calendar_today_rounded,
              size: 13,
              color: AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }

  Widget _multiChips<T>({
    required List<T> values,
    required Set<T> selected,
    required String Function(T) label,
    required VoidCallback onClear,
    required ValueChanged<T> onToggle,
  }) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        FilterChip(
          label: const Text('الكل', style: TextStyle(fontSize: 11.5)),
          selected: selected.isEmpty,
          onSelected: (_) => onClear(),
          visualDensity: VisualDensity.compact,
        ),
        for (final v in values)
          FilterChip(
            label: Text(label(v), style: const TextStyle(fontSize: 11.5)),
            selected: selected.contains(v),
            onSelected: (_) => onToggle(v),
            visualDensity: VisualDensity.compact,
          ),
      ],
    );
  }
}

class _MultiSelectDropdownField extends StatelessWidget {
  final String title;
  final List<SalesFilterOptionItem> options;
  final Set<int> selectedIds;
  final ValueChanged<Set<int>> onChanged;

  const _MultiSelectDropdownField({
    required this.title,
    required this.options,
    required this.selectedIds,
    required this.onChanged,
  });

  String _summaryText() {
    if (selectedIds.isEmpty) return 'الكل';
    final names = [
      for (final o in options)
        if (selectedIds.contains(o.id)) o.name,
    ];
    if (names.isEmpty) return 'تم تحديد ${selectedIds.length}';
    if (names.length <= 2) return names.join('، ');
    return '${names.take(2).join('، ')} (+${names.length - 2})';
  }

  Future<void> _openPicker(BuildContext context) async {
    final result = await showDialog<Set<int>>(
      context: context,
      builder: (_) => _MultiSelectPickerDialog(
        title: title,
        options: options,
        initial: selectedIds,
      ),
    );
    if (result != null) onChanged(result);
  }

  @override
  Widget build(BuildContext context) {
    final hasSelection = selectedIds.isNotEmpty;
    return InkWell(
      onTap: () => _openPicker(context),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surfaceSubtle,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: hasSelection ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                _summaryText(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: hasSelection ? FontWeight.w600 : FontWeight.normal,
                  color: hasSelection
                      ? AppColors.textPrimary
                      : AppColors.textMuted,
                ),
              ),
            ),
            if (hasSelection)
              InkWell(
                onTap: () => onChanged(const {}),
                borderRadius: BorderRadius.circular(12),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4),
                  child: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            const Icon(
              Icons.arrow_drop_down_rounded,
              size: 20,
              color: AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _MultiSelectPickerDialog extends StatefulWidget {
  final String title;
  final List<SalesFilterOptionItem> options;
  final Set<int> initial;

  const _MultiSelectPickerDialog({
    required this.title,
    required this.options,
    required this.initial,
  });

  @override
  State<_MultiSelectPickerDialog> createState() =>
      _MultiSelectPickerDialogState();
}

class _MultiSelectPickerDialogState extends State<_MultiSelectPickerDialog> {
  late final Set<int> _selected = {...widget.initial};
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = _query.trim().isEmpty
        ? widget.options
        : widget.options
            .where((o) => o.name.contains(_query.trim()))
            .toList();

    return AlertDialog(
      title: Text(
        widget.title,
        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
      ),
      contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      content: SizedBox(
        width: 360,
        height: 360,
        child: Column(
          children: [
            if (widget.options.length > 6) ...[
              TextField(
                onChanged: (v) => setState(() => _query = v),
                style: const TextStyle(fontSize: 12.5),
                decoration: InputDecoration(
                  hintText: 'بحث...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  isDense: true,
                  filled: true,
                  fillColor: AppColors.surfaceSubtle,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Checkbox(
                value: _selected.isEmpty,
                onChanged: (_) => setState(_selected.clear),
              ),
              title: const Text(
                'الكل',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
              onTap: () => setState(_selected.clear),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.builder(
                itemCount: filtered.length,
                itemBuilder: (_, i) {
                  final item = filtered[i];
                  final checked = _selected.contains(item.id);
                  return CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: checked,
                    title: Text(
                      item.name,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    onChanged: (_) => setState(() {
                      if (!checked) {
                        _selected.add(item.id);
                      } else {
                        _selected.remove(item.id);
                      }
                    }),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.pop(context, _selected),
          child: const Text('تطبيق'),
        ),
      ],
    );
  }
}
