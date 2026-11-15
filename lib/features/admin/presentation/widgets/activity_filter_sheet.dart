import 'package:flutter/material.dart';
import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/models/app_user_model.dart';
import '../../data/models/user_activity_model.dart';
import 'user_picker_screen.dart';

/// ورقة الفلترة المتقدمة لسجل النشاط — كل متغيّر متاح في مكان واحد
/// The advanced activity filter sheet: every available variable in one place.
///
/// تُرجع `ActivityFilters` عبر `Navigator.pop` ولا تكتب في المزوّد مباشرة، لتكون الشاشة
/// هي من تستدعي `applyFilters` وتُختبر الورقة بلا شبكة. قيم القوائم تُملى من [options]
/// الذي جلبه الخادم، فلا تتباعد الواجهة مع ما هو موجود فعلاً في الجدول.
/// It returns an [ActivityFilters] via `Navigator.pop` rather than writing the provider, so the
/// screen owns `applyFilters` and the sheet tests without a network. Dropdown values come from
/// [options] (server-read), so the UI can never drift from what the table actually holds.
class ActivityFilterSheet extends StatefulWidget {
  final ActivityFilters initial;
  final ActivityFilterOptions options;

  /// اسم المستخدم المحدّد إن وُجد — ليظهر البديل النصّي بدل رقم مجرّد
  /// Display name of the currently pinned user, so a name shows instead of a bare id.
  final String? userLabel;

  const ActivityFilterSheet({
    required this.initial,
    required this.options,
    this.userLabel,
    super.key,
  });

  @override
  State<ActivityFilterSheet> createState() => _ActivityFilterSheetState();
}

class _ActivityFilterSheetState extends State<ActivityFilterSheet> {
  late String? _user = widget.initial.user;
  late String? _userLabel = widget.userLabel;
  late String? _from = widget.initial.fromDate;
  late String? _to = widget.initial.toDate;
  late String? _action = widget.initial.action;
  late String? _module = widget.initial.module;
  late String? _entity = widget.initial.entityType;
  late String? _status = widget.initial.status;
  late String? _platform = widget.initial.platform;
  late String? _ip = widget.initial.ip;

  late final TextEditingController _ipCtrl = TextEditingController(text: _ip ?? '');

  @override
  void dispose() {
    _ipCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 16 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _SheetHandle(),
              const SizedBox(height: 14),
              // رأس الورقة: العنوان + زر إغلاق صريح. الورقة bottom sheet فكانت تُغلق
              // بالسحب أو النقر خارجها فقط؛ زر الإغلاق أوضح وأيسر خاصة على الحاسب.
              // Sheet header: title plus an explicit close. It is a bottom sheet, so it could
              // only be dragged or tapped-away before; a visible close is clearer, especially on desktop.
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'تصفية سجل النشاط',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'إغلاق',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close_rounded, size: 20),
                    color: AppColors.textSecondary,
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              _FieldLabel(label: 'المستخدم'),
              _UserRow(
                userId: _user,
                label: _userLabel,
                onPick: _pickUser,
                onClear: () => setState(() {
                  _user = null;
                  _userLabel = null;
                }),
                isSelf: _user == 'me',
                onSelectSelf: () => setState(() {
                  _user = 'me';
                  _userLabel = 'جلستي الحالية';
                }),
              ),
              const SizedBox(height: 16),

              _FieldLabel(label: 'الحالة'),
              _ChoiceRow(
                choices: const [
                  _Labeled(null, 'الكل'),
                  _Labeled('success', 'ناجحة'),
                  _Labeled('failed', 'فاشلة'),
                ],
                selected: _status,
                onSelected: (v) => setState(() => _status = v),
              ),
              const SizedBox(height: 16),

              _FieldLabel(label: 'النوع/القسم'),
              _ChoiceRow(
                choices: [
                  const _Labeled(null, 'الكل'),
                  for (final m in widget.options.modules)
                    _Labeled(m, permModuleLabels[m] ?? m),
                ],
                selected: _module,
                onSelected: (v) => setState(() => _module = v),
              ),
              const SizedBox(height: 16),

              _FieldLabel(label: 'العملية'),
              _Dropdown(
                value: _action,
                hint: 'كل العمليات',
                items: widget.options.actions,
                onChanged: (v) => setState(() => _action = v),
              ),
              const SizedBox(height: 14),

              _FieldLabel(label: 'الكيان (entity type)'),
              _Dropdown(
                value: _entity,
                hint: 'كل الكيانات',
                items: widget.options.entityTypes,
                onChanged: (v) => setState(() => _entity = v),
              ),
              const SizedBox(height: 14),

              _FieldLabel(label: 'المنصّة'),
              _ChoiceRow(
                choices: [
                  const _Labeled(null, 'الكل'),
                  for (final p in widget.options.platforms)
                    _Labeled(p, p),
                ],
                selected: _platform,
                onSelected: (v) => setState(() => _platform = v),
              ),
              const SizedBox(height: 16),

              _FieldLabel(label: 'الفترة'),
              Row(
                children: [
                  Expanded(
                    child: _DateField(
                      label: 'من',
                      value: _from,
                      picked: (v) => setState(() => _from = v),
                      lastDate: _to == null ? null : DateTime.tryParse(_to!),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _DateField(
                      label: 'إلى',
                      value: _to,
                      picked: (v) => setState(() => _to = v),
                      firstDate: _from == null ? null : DateTime.tryParse(_from!),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              _FieldLabel(label: 'عنوان IP'),
              TextField(
                controller: _ipCtrl,
                keyboardType: TextInputType.text,
                decoration: InputDecoration(
                  hintText: 'جزء من العنوان، مثال 192.168',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  suffixIcon: _ipCtrl.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () => setState(() {
                            _ipCtrl.clear();
                            _ip = null;
                          }),
                        ),
                ),
                onChanged: (v) => setState(() => _ip = v),
              ),
              const SizedBox(height: 18),

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _reset,
                      icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
                      label: const Text('إعادة تعيين'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textSecondary,
                        side: const BorderSide(color: AppColors.border),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _apply,
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: const Text('تطبيق'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// فتح منتقي المستخدم وإرجاع معرّفه؛ الإلغاء يترك الاختيار الحالي كما هو
  /// Open the user picker and take its id; cancelling keeps the current choice untouched.
  Future<void> _pickUser() async {
    final picked = await Navigator.of(context).push<AppUserModel>(
      MaterialPageRoute(
        builder: (_) => const UserPickerScreen(
          title: 'فلترة بالسجل',
          subtitle: 'اختر مستخدماً لتصفية سجل نشاطه',
        ),
      ),
    );
    if (picked == null || !mounted) return;

    setState(() {
      _user = picked.userId.toString();
      _userLabel = picked.displayName;
    });
  }

  void _reset() => setState(() {
    _user = null;
    _userLabel = null;
    _from = null;
    _to = null;
    _action = null;
    _module = null;
    _entity = null;
    _status = null;
    _platform = null;
    _ip = null;
    _ipCtrl.clear();
  });

  void _apply() {
    Navigator.pop(
      context,
      ActivityFilters(
        user: _user,
        fromDate: _from,
        toDate: _to,
        action: _action,
        module: _module,
        entityType: _entity,
        status: _status,
        platform: _platform,
        ip: _ip,
      ),
    );
  }
}

/// تسمية حقل فلترة
/// A filter field caption.
class _FieldLabel extends StatelessWidget {
  final String label;

  const _FieldLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}

/// صف اختيار مستخدم: زر المنتقي + شارة الاسم + مسح + «جلستي»
/// The user row: picker button, name chip, clear, and a quick "my sessions" toggle.
class _UserRow extends StatelessWidget {
  final String? userId;
  final String? label;
  final VoidCallback onPick;
  final VoidCallback onClear;
  final bool isSelf;
  final VoidCallback onSelectSelf;

  const _UserRow({
    required this.userId,
    required this.label,
    required this.onPick,
    required this.onClear,
    required this.isSelf,
    required this.onSelectSelf,
  });

  @override
  Widget build(BuildContext context) {
    final hasUser = userId != null;

    return Row(
      children: [
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onPick,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
                color: hasUser
                    ? AppColors.primary.withValues(alpha: 0.06)
                    : Colors.white,
              ),
              child: Row(
                children: [
                  Icon(
                    isSelf ? Icons.person_rounded : Icons.manage_accounts_rounded,
                    size: 18,
                    color: hasUser ? AppColors.primary : AppColors.textMuted,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label ?? 'كل المستخدمين',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: hasUser
                            ? AppColors.textPrimary
                            : AppColors.textMuted,
                      ),
                    ),
                  ),
                  if (hasUser)
                    InkWell(
                      onTap: onClear,
                      child: const Icon(Icons.close_rounded, size: 18, color: AppColors.textMuted),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          onPressed: onSelectSelf,
          style: OutlinedButton.styleFrom(
            foregroundColor: isSelf ? AppColors.primary : AppColors.textSecondary,
            side: BorderSide(
              color: isSelf ? AppColors.primary : AppColors.border,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: const Text('جلستي', style: TextStyle(fontSize: 12.5)),
        ),
      ],
    );
  }
}

/// صف chips لاختيار مفرد بقيم نصية حرة (تسمح بـ null = الكل)
/// A chip row for single-select with nullable values (null = "all").
class _ChoiceRow extends StatelessWidget {
  final List<_Labeled> choices;
  final String? selected;
  final ValueChanged<String?> onSelected;

  const _ChoiceRow({
    required this.choices,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final choice in choices)
          InkWell(
            onTap: () => onSelected(choice.value),
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: choice.value == selected
                    ? AppColors.primary.withValues(alpha: 0.1)
                    : AppColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: choice.value == selected
                      ? AppColors.primary
                      : AppColors.border,
                ),
              ),
              child: Text(
                choice.label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: choice.value == selected
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color: choice.value == selected
                      ? AppColors.primary
                      : AppColors.textSecondary,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// قائمة منسدلة لقيم نصية (عملية/كيان) مع «الكل» في أعلاها
/// A dropdown over free strings (action/entity) with an "all" entry on top.
class _Dropdown extends StatelessWidget {
  final String? value;
  final String hint;
  final List<String> items;
  final ValueChanged<String?> onChanged;

  const _Dropdown({
    required this.value,
    required this.hint,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    // القائمة قد تكون فارغة قبل أن تصل قيم الخادم؛ نُبقي خيار «الكل» وحده فلا تنفجر
    // The list may be empty before server options arrive; keep "all" so it never throws.
    final options = <String?>[null, ...items];

    return DropdownButtonFormField<String?>(
      value: options.contains(value) ? value : null,
      isExpanded: true,
      decoration: InputDecoration(
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
      items: [
        for (final item in options)
          DropdownMenuItem<String?>(
            value: item,
            child: Text(
              item ?? hint,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                color: item == null ? AppColors.textMuted : AppColors.textPrimary,
              ),
            ),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

/// حقل تاريخ يفتح منتقي التاريخ ويُنتج نص yyyy-MM-dd
/// A date field that opens the picker and yields a yyyy-MM-dd string.
class _DateField extends StatelessWidget {
  final String label;
  final String? value;
  final ValueChanged<String?> picked;
  final DateTime? firstDate;
  final DateTime? lastDate;

  const _DateField({
    required this.label,
    required this.value,
    required this.picked,
    this.firstDate,
    this.lastDate,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () async {
        final now = DateTime.now();
        var initial = DateTime.tryParse(value ?? '') ?? now;
        // تقييد القيمة المبدئية داخل الحدود المسموحة حتى لا يرفضه منتقي التاريخ
        // Clamp the initial date inside the allowed bounds or the picker would reject it.
        if (lastDate != null && initial.isAfter(lastDate!)) initial = lastDate!;
        if (firstDate != null && initial.isBefore(firstDate!)) initial = firstDate!;

        final date = await showDatePicker(
          context: context,
          initialDate: initial,
          firstDate: DateTime(2020),
          lastDate: DateTime(now.year + 1, 12, 31),
        );
        if (date == null) return;

        picked(_fmt(date));
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today_rounded, size: 15, color: AppColors.textMuted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                value ?? label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: value == null ? AppColors.textMuted : AppColors.textPrimary,
                ),
              ),
            ),
            if (value != null)
              InkWell(
                onTap: () => picked(null),
                child: const Icon(Icons.close_rounded, size: 16, color: AppColors.textMuted),
              ),
          ],
        ),
      ),
    );
  }

  static String _fmt(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

class _Labeled {
  final String? value;
  final String label;

  const _Labeled(this.value, this.label);
}

/// مقبض الورقة — إشارة أن السحب يغلق
/// The sheet handle — the cue that dragging closes it.
class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 44,
        height: 4,
        decoration: BoxDecoration(
          color: AppColors.border,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }
}

/// فتح الورقة وإرجاع الفلاتر المختارة — null يعني الإغلاق بلا تغيير
/// Open the sheet and return the chosen filters; null means it was dismissed untouched.
Future<ActivityFilters?> showActivityFilterSheet(
  BuildContext context, {
  required ActivityFilters initial,
  required ActivityFilterOptions options,
  String? userLabel,
}) {
  return showModalBottomSheet<ActivityFilters>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => ActivityFilterSheet(
      initial: initial,
      options: options,
      userLabel: userLabel,
    ),
  );
}
