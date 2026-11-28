import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/cutting_bill_filter_options_model.dart';
import '../../data/models/cutting_bill_summary_model.dart';
import '../providers/tailoring_create_providers.dart';
import '../providers/tailoring_providers.dart';

/// نتيجة لوحة الفلترة: صورة كاملة لكل الفلاتر — `null` يعني «الكل»
/// The filter sheet result: a complete picture of every filter — `null` means "all".
typedef BillsFilterResult =
    ({
      DateTime? from,
      DateTime? to,
      int? billKind,
      String? delivery,
      int? stage,
      String? payment,
      bool? urgent,
      int? branch,
      int? year,
    });

/// لوحة الفلترة الموسّعة لقائمة فواتير التفصيل
/// The extended filter sheet of the cutting-bill list.
///
/// التاريخ (نطاقات جاهزة + يدوي)، النوع، حالة التسليم، مرحلة السير، حالة الدفع
/// (لمن يملك صلاحيتها)، الاستعجال، الفرع، السنة. الخيارات الرقمية تُملأ من الخادم
/// (facets) والمراحل من قاموس ORDSTATE — لا قوائم مخترعة في العميل.
/// Date (quick ranges + manual), kind, delivery state, workflow stage, payment state
/// (for grant holders), urgency, branch and year. Numeric options are filled from the
/// server (facets) and stages from the ORDSTATE dictionary — no invented client lists.
class BillsFilterSheet extends ConsumerStatefulWidget {
  final CuttingBillsListState state;
  final bool editMode;

  const BillsFilterSheet({
    super.key,
    required this.state,
    this.editMode = false,
  });

  @override
  ConsumerState<BillsFilterSheet> createState() => _BillsFilterSheetState();
}

class _BillsFilterSheetState extends ConsumerState<BillsFilterSheet> {
  // مسودة محلية: لا تلمس حالة القائمة إلا عند «تطبيق».
  // A local draft: the list state is touched only on "apply".
  DateTime? _from;
  DateTime? _to;
  int? _billKind;
  String? _delivery;
  int? _stage;
  String? _payment;
  bool? _urgent;
  int? _branch;
  int? _year;

  @override
  void initState() {
    super.initState();
    final s = widget.state;
    _from = s.fromDate;
    _to = s.toDate;
    _billKind = s.billKind;
    _delivery = s.delivery;
    _stage = s.stage;
    _payment = s.payment;
    _urgent = s.urgent;
    _branch = s.branch;
    _year = s.year;
  }

  String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  /// النطاقات الجاهزة قرار مكتمل فتُطبّق فوراً داخل المسودة
  /// Quick ranges are a complete decision, applied to the draft immediately.
  void _quick(String type) {
    final now = DateTime.now();
    final (DateTime? from, DateTime? to) = switch (type) {
      'today' => (now, now),
      'week' => (now.subtract(const Duration(days: 7)), now),
      'month' => (DateTime(now.year, now.month, 1), now),
      'year' => (DateTime(now.year, 1, 1), now),
      _ => (null, null),
    };
    setState(() {
      _from = from;
      _to = to;
    });
  }

  Future<void> _pick(bool isFrom) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: (isFrom ? _from : _to) ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: isFrom ? 'اختر تاريخ البداية' : 'اختر تاريخ النهاية',
      cancelText: 'إلغاء',
      confirmText: 'تحديد',
    );
    if (picked == null) return;
    setState(() => isFrom ? _from = picked : _to = picked);
  }

  void _apply() {
    if (_from != null && _to != null && _from!.isAfter(_to!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تاريخ البداية بعد تاريخ النهاية')),
      );
      return;
    }
    Navigator.of(context).pop((
      from: _from,
      to: _to,
      billKind: _billKind,
      delivery: _delivery,
      stage: _stage,
      payment: _payment,
      urgent: _urgent,
      branch: _branch,
      year: _year,
    ));
  }

  /// مسح الكل يعيد صورة فارغة كاملة (لا إلغاء)
  /// Clear-all returns a complete empty picture (not a cancel).
  void _clearAll() {
    Navigator.of(context).pop((
      from: null,
      to: null,
      billKind: null,
      delivery: null,
      stage: null,
      payment: null,
      urgent: null,
      branch: null,
      year: null,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final options =
        (widget.editMode
                ? ref.watch(tailoringEditFilterOptionsProvider)
                : ref.watch(cuttingBillFilterOptionsProvider))
            .value ??
        CuttingBillFilterOptions.empty;
    final reference = ref.watch(tailoringReferenceProvider).value;
    final stages = reference?.activeStages ?? const [];
    final canPayments =
        widget.editMode ||
        ref.watch(
          authNotifierProvider.select((a) => a.can(Perm.tailoringPaymentsView)),
        );

    return Padding(
      padding: EdgeInsets.only(
        left: 18,
        right: 18,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 18,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.filter_alt_rounded,
                  size: 20,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'فلترة الفواتير',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(null),
                  icon: const Icon(Icons.close_rounded, size: 20),
                  tooltip: 'إغلاق',
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionTitle('التاريخ'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _quickChip('اليوم', 'today'),
                        _quickChip('الأسبوع', 'week'),
                        _quickChip('الشهر', 'month'),
                        _quickChip('السنة', 'year'),
                        _quickChip('الكل', 'all'),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _dateField(
                            'من تاريخ',
                            _from,
                            () => _pick(true),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _dateField(
                            'إلى تاريخ',
                            _to,
                            () => _pick(false),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _sectionTitle('نوع الفاتورة'),
                    _dropdown<int>(
                      value: _billKind,
                      hint: 'كل الأنواع',
                      items: [
                        // النوع باسمه من خريطة النظام القديم (عادية/موقفة/ملغية/معلقة)،
                        // والكود الخام احتياط فقط إن ظهر كود لم تُعرف تسميته.
                        // The kind by its legacy-system name (normal/stopped/cancelled/pending);
                        // the raw code is a fallback only for an unnamed code.
                        for (final kind in options.billKinds)
                          DropdownMenuItem(
                            value: kind,
                            child: Text(cuttingBillKindName(kind) ?? ''),
                          ),
                      ],
                      onChanged: (v) => setState(() => _billKind = v),
                    ),
                    const SizedBox(height: 16),
                    _sectionTitle('حالة التسليم'),
                    _choices<String>(
                      value: _delivery,
                      options: const [
                        (null, 'الكل'),
                        ('pending', 'قيد التنفيذ'),
                        ('delivered', 'مُسلَّمة'),
                      ],
                      onChanged: (v) => setState(() => _delivery = v),
                    ),
                    const SizedBox(height: 16),
                    _sectionTitle('مرحلة التنفيذ'),
                    _dropdown<int>(
                      value: _stage,
                      hint: 'كل المراحل',
                      items: [
                        for (final stage in stages)
                          DropdownMenuItem(
                            value: stage.ordsid,
                            child: Text(
                              stage.ordsname ?? 'مرحلة ${stage.ordsid}',
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(() => _stage = v),
                    ),
                    // حالة الدفع تُعرض فقط لمن يملك صلاحيتها — والخادم يحجبها أصلاً.
                    // The payment state is offered only to grant holders — the server
                    // gates it anyway.
                    if (canPayments) ...[
                      const SizedBox(height: 16),
                      _sectionTitle('حالة الدفع'),
                      _choices<String>(
                        value: _payment,
                        options: const [
                          (null, 'الكل'),
                          ('paid', 'مدفوعة'),
                          ('partial', 'جزئية'),
                          ('unpaid', 'غير مدفوعة'),
                        ],
                        onChanged: (v) => setState(() => _payment = v),
                      ),
                    ],
                    const SizedBox(height: 16),
                    _sectionTitle('الاستعجال'),
                    _choices<bool>(
                      value: _urgent,
                      options: const [
                        (null, 'الكل'),
                        (true, 'مستعجلة'),
                        (false, 'غير مستعجلة'),
                      ],
                      onChanged: (v) => setState(() => _urgent = v),
                    ),
                    const SizedBox(height: 16),
                    _sectionTitle('الفرع'),
                    _dropdown<int>(
                      value: _branch,
                      hint: 'كل الفروع',
                      items: [
                        for (final branch in options.branches)
                          DropdownMenuItem(
                            value: branch,
                            child: Text('فرع $branch'),
                          ),
                      ],
                      onChanged: (v) => setState(() => _branch = v),
                    ),
                    const SizedBox(height: 16),
                    _sectionTitle('سنة الفاتورة'),
                    _dropdown<int>(
                      value: _year,
                      hint: 'كل السنوات',
                      items: [
                        for (final year in options.years)
                          DropdownMenuItem(value: year, child: Text('$year')),
                      ],
                      onChanged: (v) => setState(() => _year = v),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _clearAll,
                    icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
                    label: Text('مسح الكل', style: TextStyle(fontSize: 12)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.border),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: _apply,
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: Text(
                      'تطبيق الفلاتر',
                      style: TextStyle(fontSize: 12.5),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }

  Widget _quickChip(String label, String type) {
    return ActionChip(
      label: Text(label, style: const TextStyle(fontSize: 11.5)),
      onPressed: () => _quick(type),
      backgroundColor: AppColors.surfaceSubtle,
      side: const BorderSide(color: AppColors.border),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _dateField(String label, DateTime? value, VoidCallback onTap) {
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
            const Icon(
              Icons.event_rounded,
              size: 15,
              color: AppColors.textMuted,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                value == null ? label : _fmt(value),
                style: TextStyle(
                  fontSize: 12,
                  color:
                      value == null
                          ? AppColors.textMuted
                          : AppColors.textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// قائمة منسدلة موحّدة الشكل — أول عنصر «الكل» بقيمة `null`
  /// A uniform dropdown — the first item is "all" with a `null` value.
  Widget _dropdown<T>({
    required T? value,
    required String hint,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return DropdownButtonFormField<T>(
      value: value,
      isExpanded: true,
      decoration: InputDecoration(
        filled: true,
        fillColor: AppColors.surfaceSubtle,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.border),
        ),
      ),
      hint: Text(
        hint,
        style: TextStyle(fontSize: 12, color: AppColors.textMuted),
      ),
      style: TextStyle(fontSize: 12.5, color: AppColors.textPrimary),
      items: [DropdownMenuItem<T>(value: null, child: Text(hint)), ...items],
      onChanged: onChanged,
    );
  }

  /// شرائح اختيار موحّدة — قيمة `null` تعني «الكل»
  /// Uniform choice chips — a `null` value means "all".
  Widget _choices<T>({
    required T? value,
    required List<(T?, String)> options,
    required ValueChanged<T?> onChanged,
  }) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (option, label) in options)
          ChoiceChip(
            label: Text(label, style: const TextStyle(fontSize: 11.5)),
            selected: value == option,
            onSelected: (_) => onChanged(option),
            selectedColor: AppColors.primary.withValues(alpha: 0.14),
            backgroundColor: AppColors.surfaceSubtle,
            side: BorderSide(
              color: value == option ? AppColors.primary : AppColors.border,
            ),
            labelStyle: TextStyle(
              fontWeight: FontWeight.w700,
              color:
                  value == option ? AppColors.primary : AppColors.textSecondary,
            ),
            visualDensity: VisualDensity.compact,
          ),
      ],
    );
  }
}
