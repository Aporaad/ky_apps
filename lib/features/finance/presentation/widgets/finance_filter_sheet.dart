import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/finance_document_key.dart';
import '../../data/models/finance_list_query.dart';
import '../../data/models/finance_parse.dart';
import '../../data/models/finance_reference_model.dart';
import '../providers/finance_providers.dart';
import 'account_picker_sheet.dart';

/// Only endpoint-supported criteria are offered for each list variant.
class FinanceFilterSheet extends ConsumerStatefulWidget {
  final FinanceFilters initial;
  final EntryStatus? status;
  final VoucherDirection? direction;
  const FinanceFilterSheet({
    super.key,
    required this.initial,
    this.status,
    this.direction,
  }) : assert((status == null) != (direction == null));

  @override
  ConsumerState<FinanceFilterSheet> createState() => _FinanceFilterSheetState();
}

class _FinanceFilterSheetState extends ConsumerState<FinanceFilterSheet> {
  final _form = GlobalKey<FormState>();
  late DateTime? _from = widget.initial.fromDate;
  late DateTime? _to = widget.initial.toDate;
  late final Set<int> _types = {...widget.initial.types};
  late String? _source = widget.initial.source;
  late int? _accNo = widget.initial.accNo;
  String? _accName;
  late int? _currency = widget.initial.curNo;
  late bool _mine = widget.initial.mine;
  late bool _editable = widget.initial.editable;
  late bool _periodic = widget.initial.periodic;
  late bool? _linked = widget.initial.linked;
  late final _min = TextEditingController(
    text: widget.initial.minAmount?.toString() ?? '',
  );
  late final _max = TextEditingController(
    text: widget.initial.maxAmount?.toString() ?? '',
  );
  late final _customer = TextEditingController(
    text: widget.initial.custNo?.toString() ?? '',
  );
  late final _year = TextEditingController(
    text: widget.initial.year?.toString() ?? '',
  );
  String? _error;

  @override
  void dispose() {
    for (final controller in [_min, _max, _customer, _year]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _date(bool start) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: (start ? _from : _to) ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2199, 12, 31),
    );
    if (selected != null && mounted) {
      setState(() => start ? _from = selected : _to = selected);
    }
  }

  void _preset(int days) {
    final now = DateUtils.dateOnly(DateTime.now());
    setState(() {
      _to = now;
      _from =
          days == 0
              ? DateTime(now.year, now.month)
              : now.subtract(Duration(days: days - 1));
    });
  }

  void _apply() {
    // Some fields may be outside the lazy list viewport; validate their controllers too.
    for (final field in [
      (_min, false),
      (_max, false),
      (_customer, true),
      (_year, true),
    ]) {
      final error = _numberError(field.$1.text, field.$1, field.$2);
      if (error != null) {
        _form.currentState?.validate();
        setState(() => _error = error);
        return;
      }
    }
    if (_form.currentState?.validate() != true) return;
    final filters = FinanceFilters(
      fromDate: _from,
      toDate: _to,
      types: Set.unmodifiable(_types),
      source: _source,
      accNo: _accNo,
      custNo: int.tryParse(_customer.text.trim()),
      curNo: _currency,
      year: int.tryParse(_year.text.trim()),
      minAmount: double.tryParse(_min.text.trim()),
      maxAmount: double.tryParse(_max.text.trim()),
      mine: _mine,
      editable: _editable,
      periodic: _periodic,
      linked: _linked,
    );
    if (filters.validationError != null) {
      setState(() => _error = filters.validationError);
      return;
    }
    Navigator.pop(context, filters);
  }

  @override
  Widget build(BuildContext context) {
    final reference = ref.watch(financeReferenceProvider);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .85,
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  'فلترة النتائج',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ActionChip(
                      label: const Text('اليوم'),
                      onPressed: () => _preset(1),
                    ),
                    ActionChip(
                      label: const Text('آخر 7 أيام'),
                      onPressed: () => _preset(7),
                    ),
                    ActionChip(
                      label: const Text('هذا الشهر'),
                      onPressed: () => _preset(0),
                    ),
                    ActionChip(
                      label: const Text('كل الفترات'),
                      onPressed:
                          () => setState(() {
                            _from = null;
                            _to = null;
                          }),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _date(true),
                      icon: const Icon(Icons.date_range),
                      label: Text('من: ${financeDisplayDate(_from)}'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _date(false),
                      icon: const Icon(Icons.date_range),
                      label: Text('إلى: ${financeDisplayDate(_to)}'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final account = await showFinanceAccountPicker(context);
                    if (account != null && mounted) {
                      setState(() {
                        _accNo = account.accNo;
                        _accName = account.accName;
                      });
                    }
                  },
                  icon: const Icon(Icons.account_tree_outlined),
                  label: Text(
                    _accNo == null
                        ? 'اختيار الحساب'
                        : '$_accNo ${_accName ?? ''}',
                  ),
                ),
                if (_accNo != null)
                  TextButton(
                    onPressed:
                        () => setState(() {
                          _accNo = null;
                          _accName = null;
                        }),
                    child: const Text('مسح الحساب'),
                  ),
                const SizedBox(height: 12),
                _number(_min, 'أقل مبلغ'),
                const SizedBox(height: 12),
                _number(_max, 'أكبر مبلغ'),
                const SizedBox(height: 12),
                if (widget.direction != null) ...[
                  _number(_customer, 'رقم العميل', integer: true),
                  const SizedBox(height: 12),
                  _number(_year, 'السنة المالية', integer: true),
                  const SizedBox(height: 12),
                ],
                if (widget.status != EntryStatus.temp)
                  reference.when(
                    loading: () => const LinearProgressIndicator(),
                    error:
                        (error, _) => Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(error.toString()),
                            TextButton(
                              onPressed:
                                  () =>
                                      ref.invalidate(financeReferenceProvider),
                              child: const Text('إعادة تحميل الخيارات'),
                            ),
                          ],
                        ),
                    data: _referenceFields,
                  ),
                if (widget.status != EntryStatus.temp)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('عمليات المستخدم الحالي فقط'),
                    value: _mine,
                    onChanged:
                        (value) => setState(() => _mine = value ?? false),
                  ),
                if (widget.status == EntryStatus.posted)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('القيود اليدوية فقط'),
                    value: _editable,
                    onChanged:
                        (value) => setState(() => _editable = value ?? false),
                  ),
                if (widget.status == EntryStatus.temp)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('القيود الدورية فقط'),
                    value: _periodic,
                    onChanged:
                        (value) => setState(() => _periodic = value ?? false),
                  ),
                if (widget.direction == VoucherDirection.receipt) ...[
                  const Text('الارتباط بفاتورة'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final option in <(bool?, String)>[
                        (null, 'الكل'),
                        (true, 'مرتبط'),
                        (false, 'غير مرتبط'),
                      ])
                        ChoiceChip(
                          label: Text(option.$2),
                          selected: _linked == option.$1,
                          onSelected:
                              (_) => setState(() => _linked = option.$1),
                        ),
                    ],
                  ),
                ],
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      _error!,
                      style: TextStyle(color: AppColors.error),
                    ),
                  ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _apply,
                  child: const Text('تطبيق الفلاتر'),
                ),
                TextButton(
                  onPressed:
                      () => Navigator.pop(context, const FinanceFilters()),
                  child: const Text('مسح كل الفلاتر'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _referenceFields(FinanceReference reference) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (widget.status == EntryStatus.posted) ...[
        const Text('نوع القيد'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final type in reference.entryTypes)
              FilterChip(
                label: Text(type.name),
                selected: _types.contains(type.no),
                onSelected:
                    (selected) => setState(
                      () =>
                          selected
                              ? _types.add(type.no)
                              : _types.remove(type.no),
                    ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        const Text('المصدر'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text('الكل'),
              selected: _source == null,
              onSelected: (_) => setState(() => _source = null),
            ),
            for (final source in reference.sources)
              ChoiceChip(
                label: Text(source),
                selected: _source == source,
                onSelected: (_) => setState(() => _source = source),
              ),
          ],
        ),
      ],
      if (widget.direction != null) ...[
        const Text('العملة'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text('الكل'),
              selected: _currency == null,
              onSelected: (_) => setState(() => _currency = null),
            ),
            for (final currency in reference.currencies)
              ChoiceChip(
                label: Text(currency.curName),
                selected: _currency == currency.curNo,
                onSelected: (_) => setState(() => _currency = currency.curNo),
              ),
          ],
        ),
      ],
    ],
  );

  Widget _number(
    TextEditingController controller,
    String label, {
    bool integer = false,
  }) => TextFormField(
    controller: controller,
    keyboardType: TextInputType.numberWithOptions(decimal: !integer),
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    validator: (text) => _numberError(text ?? '', controller, integer),
  );

  String? _numberError(
    String text,
    TextEditingController controller,
    bool integer,
  ) {
    final value = text.trim();
    if (value.isEmpty) return null;
    final number = integer ? int.tryParse(value) : double.tryParse(value);
    if (number == null ||
        !number.isFinite ||
        number < 0 ||
        (integer && number == 0)) {
      return 'أدخل رقماً صالحاً';
    }
    if (controller == _year && (number < 1900 || number > 2199)) {
      return 'السنة بين 1900 و2199';
    }
    return null;
  }
}
