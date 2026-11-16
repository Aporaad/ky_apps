import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/sales_filter_options_model.dart';

/// نتيجة لوحة فلترة المردودات. / the returns filter sheet result.
class SalesReturnFilterResult {
  final DateTime? from;
  final DateTime? to;
  final int? billType;
  final double? min;
  final double? max;
  final int? branch;
  final int? year;

  const SalesReturnFilterResult({
    this.from,
    this.to,
    this.billType,
    this.min,
    this.max,
    this.branch,
    this.year,
  });
}

/// لوحة فلترة مردودات المبيعات: مدة، نوع، مبلغ، فرع، سنة.
/// The sales-returns filter sheet: period, type, amount, branch, year.
class SalesReturnFilterSheet extends StatefulWidget {
  final SalesReturnFilterResult initial;
  final SalesFilterOptions options;

  const SalesReturnFilterSheet({
    super.key,
    required this.initial,
    required this.options,
  });

  @override
  State<SalesReturnFilterSheet> createState() => _SalesReturnFilterSheetState();
}

class _SalesReturnFilterSheetState extends State<SalesReturnFilterSheet> {
  late DateTime? _from = widget.initial.from;
  late DateTime? _to = widget.initial.to;
  late int? _billType = widget.initial.billType;
  late final TextEditingController _minCtrl =
      TextEditingController(text: widget.initial.min?.toString() ?? '');
  late final TextEditingController _maxCtrl =
      TextEditingController(text: widget.initial.max?.toString() ?? '');
  late int? _branch = widget.initial.branch;
  late int? _year = widget.initial.year;

  @override
  void dispose() {
    _minCtrl.dispose();
    _maxCtrl.dispose();
    super.dispose();
  }

  double? _parse(TextEditingController c) => double.tryParse(c.text.trim());

  Future<void> _pickDate({required bool isFrom}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: (isFrom ? _from : _to) ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 366)),
    );
    if (picked == null) return;
    setState(() => isFrom ? _from = picked : _to = picked);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              margin: const EdgeInsets.symmetric(vertical: 8),
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _label('النطاق الزمني'),
                    Row(
                      children: [
                        Expanded(
                          child: _dateField('من', _from, () => _pickDate(isFrom: true),
                              () => setState(() => _from = null)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _dateField('إلى', _to, () => _pickDate(isFrom: false),
                              () => setState(() => _to = null)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (widget.options.billTypes.isNotEmpty) ...[
                      _label('نوع الفاتورة'),
                      _choiceChips<int>(
                        values: widget.options.billTypes,
                        selected: _billType,
                        label: (v) => 'نوع $v',
                        onSelected: (v) => setState(() => _billType = v),
                      ),
                      const SizedBox(height: 14),
                    ],
                    _label('نطاق المبلغ (الصافي)'),
                    Row(
                      children: [
                        Expanded(child: _field(_minCtrl, 'من')),
                        const SizedBox(width: 8),
                        Expanded(child: _field(_maxCtrl, 'إلى')),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (widget.options.branches.isNotEmpty) ...[
                      _label('الفرع'),
                      _choiceChips<int>(
                        values: widget.options.branches,
                        selected: _branch,
                        label: (v) => 'فرع $v',
                        onSelected: (v) => setState(() => _branch = v),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (widget.options.years.isNotEmpty) ...[
                      _label('السنة'),
                      _choiceChips<int>(
                        values: widget.options.years,
                        selected: _year,
                        label: (v) => '$v',
                        onSelected: (v) => setState(() => _year = v),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setState(() {
                        _from = _to = null;
                        _billType = _branch = _year = null;
                        _minCtrl.clear();
                        _maxCtrl.clear();
                      }),
                      child: const Text('مسح'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => Navigator.pop(
                        context,
                        SalesReturnFilterResult(
                          from: _from,
                          to: _to,
                          billType: _billType,
                          min: _parse(_minCtrl),
                          max: _parse(_maxCtrl),
                          branch: _branch,
                          year: _year,
                        ),
                      ),
                      child: const Text('تطبيق'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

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

  Widget _field(TextEditingController c, String hint) => TextField(
        controller: c,
        keyboardType: TextInputType.number,
        style: const TextStyle(fontSize: 13),
        decoration: InputDecoration(
          hintText: hint,
          isDense: true,
          filled: true,
          fillColor: AppColors.surfaceSubtle,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.border),
          ),
        ),
      );

  Widget _dateField(
    String label,
    DateTime? value,
    VoidCallback onPick,
    VoidCallback onClear,
  ) {
    final text = value == null
        ? null
        : '${value.day.toString().padLeft(2, '0')}/'
            '${value.month.toString().padLeft(2, '0')}/${value.year}';
    return InkWell(
      onTap: onPick,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surfaceSubtle,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Text('$label:', style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
            const SizedBox(width: 6),
            Expanded(
              child: Text(text ?? '—', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
            ),
            if (value != null)
              InkWell(onTap: onClear, child: const Icon(Icons.close_rounded, size: 15)),
          ],
        ),
      ),
    );
  }

  Widget _choiceChips<T>({
    required List<T> values,
    required T? selected,
    required String Function(T) label,
    required ValueChanged<T?> onSelected,
  }) {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        ChoiceChip(
          label: const Text('الكل'),
          selected: selected == null,
          onSelected: (_) => onSelected(null),
        ),
        for (final v in values)
          ChoiceChip(
            label: Text(label(v)),
            selected: selected == v,
            onSelected: (_) => onSelected(v),
          ),
      ],
    );
  }
}
