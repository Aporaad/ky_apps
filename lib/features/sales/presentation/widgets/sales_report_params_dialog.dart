import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/sales_filter_options_model.dart';
import '../providers/sales_providers.dart';

/// حوار معطيات التقرير — يُفتح عند دخول القسم قبل أي طلب، ثم تُعرض النتائج.
/// The report-parameters dialog — opens when the section is entered, before any request.
class SalesReportParamsDialog extends StatefulWidget {
  final SalesFilterOptions options;
  final SalesReportParams? initial;

  const SalesReportParamsDialog({super.key, required this.options, this.initial});

  @override
  State<SalesReportParamsDialog> createState() => _SalesReportParamsDialogState();
}

class _SalesReportParamsDialogState extends State<SalesReportParamsDialog> {
  late DateTime? _from = widget.initial?.fromDate;
  late DateTime? _to = widget.initial?.toDate;
  late int? _billType = widget.initial?.billType;
  late String? _paymentStatus = widget.initial?.paymentStatus;
  late String? _paymentMethod = widget.initial?.paymentMethod;
  late final double? _min = widget.initial?.minAmount;
  late final double? _max = widget.initial?.maxAmount;
  late int? _branch = widget.initial?.branch;
  late int? _year = widget.initial?.year;

  final _minCtrl = TextEditingController();
  final _maxCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _minCtrl.text = _min?.toString() ?? '';
    _maxCtrl.text = _max?.toString() ?? '';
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

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('معطيات تقرير المبيعات',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 6,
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
                  Expanded(child: _dateField('من', _from, () => _pick(isFrom: true))),
                  const SizedBox(width: 8),
                  Expanded(child: _dateField('إلى', _to, () => _pick(isFrom: false))),
                ],
              ),
              const SizedBox(height: 12),
              _label('حالة السداد'),
              Wrap(
                spacing: 8,
                children: [
                  for (final f in SalesPaymentFilter.values)
                    ChoiceChip(
                      label: Text(f.label),
                      selected: _paymentStatus == f.key,
                      onSelected: (_) => setState(() => _paymentStatus =
                          _paymentStatus == f.key ? null : f.key),
                    ),
                ],
              ),
              if (widget.options.billTypes.isNotEmpty) ...[
                const SizedBox(height: 12),
                _label('نوع الفاتورة'),
                _chips<int>(
                  values: widget.options.billTypes,
                  selected: _billType,
                  label: (v) => 'نوع $v',
                  onSelected: (v) => setState(() => _billType = v),
                ),
              ],
              if (widget.options.paymentMethods.isNotEmpty) ...[
                const SizedBox(height: 12),
                _label('نوع السداد'),
                _chips<String>(
                  values: widget.options.paymentMethods,
                  selected: _paymentMethod,
                  label: (v) => v,
                  onSelected: (v) => setState(() => _paymentMethod = v),
                ),
              ],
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
              if (widget.options.branches.isNotEmpty) ...[
                const SizedBox(height: 12),
                _label('الفرع'),
                _chips<int>(
                  values: widget.options.branches,
                  selected: _branch,
                  label: (v) => 'فرع $v',
                  onSelected: (v) => setState(() => _branch = v),
                ),
              ],
              if (widget.options.years.isNotEmpty) ...[
                const SizedBox(height: 12),
                _label('السنة'),
                _chips<int>(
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
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary, foregroundColor: Colors.white),
          onPressed: () => Navigator.pop(
            context,
            SalesReportParams(
              fromDate: _from,
              toDate: _to,
              billType: _billType,
              paymentStatus: _paymentStatus,
              paymentMethod: _paymentMethod,
              minAmount: double.tryParse(_minCtrl.text.trim()),
              maxAmount: double.tryParse(_maxCtrl.text.trim()),
              branch: _branch,
              year: _year,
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
        child: Text(text,
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary)),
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surfaceSubtle,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Text('$label:',
                style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
            const SizedBox(width: 6),
            Expanded(
              child: Text(text ?? '—',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
            ),
            const Icon(Icons.calendar_today_rounded, size: 13, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _chips<T>({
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
