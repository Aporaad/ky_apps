import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../data/models/finance_form_models.dart';
import '../../data/models/finance_parse.dart';
import '../../data/models/finance_reference_model.dart';
import '../../data/models/journal_entry_model.dart';
import '../providers/finance_providers.dart';
import '../widgets/account_picker_sheet.dart';

/// نموذج القيد: إنشاء (مؤقت / مرحل / إقفال) وتعديل، بمحرّر سطور ومجاميع حيّة
/// The entry form: create (temporary / posted / closing) and edit, with a line editor and live
/// totals.
///
/// ── التوازن يُحسب بالمعادل المحلي على الشاشة قبل الإرسال، بنفس قاعدة الخادم (تقريب كل سطر
///    ثم جمع المعادلات) — فلا يُرسل قيد يرفضه الخادم بعد أن بدا متوازناً في العين.
/// ── Balance is computed on local equivalents before sending, using the server's own rule
///    (round each line, then sum the equivalents), so a document that looks balanced is not
///    refused on arrival.
///
/// ── السطر مدين أو دائن لا الاثنان: الكتابة في أحدهما تصفّر الآخر بدل ترك خطأ تحقّق للحفظ.
/// ── A line is a debit or a credit, never both: typing in one clears the other instead of
///    leaving a validation error for save time.
class EntryFormScreen extends ConsumerStatefulWidget {
  final EntryFormMode mode;
  final EntryKey? existing;
  const EntryFormScreen({super.key, required this.mode, this.existing});

  bool get isEdit => existing != null;

  @override
  ConsumerState<EntryFormScreen> createState() => _EntryFormScreenState();
}

class _EntryFormScreenState extends ConsumerState<EntryFormScreen> {
  final _details = TextEditingController();
  final List<_LineDraft> _lines = [];
  DateTime _date = DateTime.now();
  bool _periodic = false;
  bool _saving = false;
  bool _bootstrapped = false;
  String? _error;
  int _nextLineId = 0;

  /// الوضع الحقيقي: يُقرأ من القيد المحمَّل عند التعديل، فقيد الإقفال يُعدَّل بإقفاله لا كيومية
  /// The real mode: read from the loaded entry when editing, so a closing entry is edited as a
  /// closing entry rather than as a journal one.
  ///
  /// ── المستدعي يعرف الحالة (مرحل/مؤقت) لا النوع؛ النوع لا يظهر إلا في تفاصيل القيد.
  /// ── The caller knows the status (posted/temporary), not the type; the type only appears in
  ///    the entry detail.
  EntryFormMode? _loadedMode;

  EntryFormMode get _mode => _loadedMode ?? widget.mode;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reference = ref.watch(financeReferenceProvider);
    final detail =
        widget.existing == null
            ? null
            : ref.watch(entryDetailProvider(widget.existing!));

    if (detail != null) {
      return detail.when(
        loading: () => _shell(const Center(child: CircularProgressIndicator())),
        error:
            (error, _) => _shell(
              _errorState(
                error,
                () => ref.invalidate(entryDetailProvider(widget.existing!)),
              ),
            ),
        data:
            (entry) => entry.summary.isEditable
                ? reference.when(
                  loading: () => _shell(_loading()),
                  error:
                      (error, _) => _shell(
                        _errorState(
                          error,
                          () => ref.invalidate(financeReferenceProvider),
                        ),
                      ),
                  data: (ref0) => _form(ref0, entry),
                )
                : _shell(
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'هذا القيد غير قابل للتعديل — للعرض فقط',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  ),
                ),
      );
    }

    return reference.when(
      loading: () => _shell(_loading()),
      error:
          (error, _) => _shell(
            _errorState(error, () => ref.invalidate(financeReferenceProvider)),
          ),
      data: (ref0) => _form(ref0, null),
    );
  }

  Widget _shell(Widget body) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(title: Text(_title)),
    body: body,
  );

  String get _title {
    if (widget.isEdit) return 'تعديل القيد ${widget.existing!.entryNo}';
    return switch (_mode) {
      EntryFormMode.temp => 'قيد مؤقت جديد',
      EntryFormMode.closing => 'قيد إقفال جديد',
      EntryFormMode.posted => 'قيد يومية جديد',
    };
  }

  Widget _loading() => const Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircularProgressIndicator(),
        SizedBox(height: 12),
        Text('جارٍ تحميل نموذج القيد...'),
      ],
    ),
  );

  Widget _errorState(Object error, VoidCallback onRetry) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline, size: 40, color: AppColors.error),
          const SizedBox(height: 10),
          Text(error.toString(), textAlign: TextAlign.center, softWrap: true),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('إعادة المحاولة'),
          ),
        ],
      ),
    ),
  );

  /// تهيئة النموذج مرة واحدة فقط — إعادة البناء لا تمس ما كتبه المستخدم
  /// Initialise the form exactly once — a rebuild never touches what the user has typed.
  void _bootstrap(FinanceReference reference, JournalEntryDetail? detail) {
    if (_bootstrapped) return;
    _bootstrapped = true;

    if (detail != null) {
      final data = EntryFormData.fromDetail(detail);
      _loadedMode = data.mode;
      _details.text = data.details;
      _date = data.date;
      _periodic = data.periodic;
      for (final line in data.lines) {
        _lines.add(_LineDraft.from(line, _nextLineId++));
      }
    } else {
      final today = reference.today ?? DateTime.now();
      _date = DateTime(today.year, today.month, today.day);
      _lines.addAll([
        _LineDraft.empty(_nextLineId++),
        _LineDraft.empty(_nextLineId++),
      ]);
    }
  }

  EntryFormData get _data => EntryFormData(
    mode: _mode,
    date: _date,
    details: _details.text,
    periodic: _periodic,
    lines: [for (final line in _lines) line.toDraft()],
  );

  Widget _form(FinanceReference reference, JournalEntryDetail? detail) {
    _bootstrap(reference, detail);
    final data = _data;
    // مزوّد الطفرات autoDispose: مراقبته هنا تُبقيه حيّاً حتى نهاية الحفظ،
    // وبدونها يُغلق فور القراءة فيعود الحفظ بلا نتيجة ولا رسالة.
    // The mutations provider is autoDispose: watching it here keeps it alive until the
    // save finishes; without it the provider closes right after being read and the save
    // returns with neither a result nor a message.
    final busy = _saving || ref.watch(financeMutationsProvider).isLoading;
    final limit = data.detailsLimit;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(_title),
        actions: [
          IconButton(
            tooltip: 'حفظ',
            onPressed: busy ? null : _save,
            icon:
                busy
                    ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                    : const Icon(Icons.save_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 28),
        children: [
          _card(
            title: 'بيانات القيد',
            icon: Icons.description_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: busy ? null : _pickDate,
                      icon: const Icon(Icons.event_outlined, size: 18),
                      label: Text('التاريخ: ${financeDisplayDate(_date)}'),
                    ),
                    if (_mode == EntryFormMode.temp)
                      FilterChip(
                        label: const Text('قيد دوري'),
                        selected: _periodic,
                        onSelected:
                            (value) => setState(() => _periodic = value),
                      ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: .08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _mode.label,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _details,
                  maxLength: limit,
                  maxLines: 2,
                  minLines: 1,
                  onChanged: (_) => setState(() => _error = null),
                  decoration: InputDecoration(
                    labelText: 'بيان القيد',
                    helperText: 'حتى $limit حرفاً',
                    border: const OutlineInputBorder(),
                    counterText: '${_details.text.characters.length} / $limit',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _card(
            title: 'سطور القيد (${_lines.length})',
            icon: Icons.table_rows_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final line in _lines)
                  Padding(
                    key: ValueKey(line.id),
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _LineTile(
                      draft: line.toDraft(),
                      reference: reference,
                      canRemove: _lines.length > 2,
                      enabled: !busy,
                      onChanged: (draft) => setState(() => line.update(draft)),
                      onRemove: () => setState(() => _lines.remove(line)),
                    ),
                  ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed:
                          busy || _lines.length >= reference.maxLines
                              ? null
                              : () => setState(
                                () => _lines.add(_LineDraft.empty(_nextLineId++)),
                              ),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('إضافة سطر'),
                    ),
                    TextButton.icon(
                      onPressed: busy ? null : _balanceByCounterpart,
                      icon: const Icon(Icons.balance, size: 18),
                      label: const Text('موازنة السطر الأخير'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _totalsCard(data.totals),
          if (_error != null)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: .08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.error.withValues(alpha: .3),
                ),
              ),
              child: Text(
                _error!,
                softWrap: true,
                style: TextStyle(color: AppColors.error, fontSize: 12),
              ),
            ),
          const SizedBox(height: 16),
          PermissionGate(
            code:
                widget.isEdit
                    ? '${_mode.status.module}.update'
                    : _mode.createCode,
            child: PermissionGate(
              // قيد الإقفال يحتاج منحته الخاصة حتى في التعديل — كما يفحص الخادم
              // A closing entry needs its own grant even when editing — exactly what the server checks.
              code:
                  _mode == EntryFormMode.closing
                      ? Perm.journalClosingCreate
                      : null,
              child: FilledButton.icon(
                onPressed: busy ? null : _save,
                icon:
                    busy
                        ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                        : const Icon(Icons.save_rounded, size: 18),
                label: Text(widget.isEdit ? 'حفظ التعديل' : 'حفظ القيد'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// بطاقة بيضاء بعنوان — نفس شكل بطاقات الأقسام في التطبيق
  /// A white titled card — the app's section-card shape.
  Widget _card({
    required String title,
    required IconData icon,
    required Widget child,
  }) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.border.withValues(alpha: .7)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: AppColors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                softWrap: true,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );

  /// بطاقة المجاميع أثناء التحرير: مدين ودائن ومؤشر توازن حيّ
  /// The totals card while editing: debit, credit and a live balance chip.
  ///
  /// ── مؤشر التوازن خاص بالمحرّر لا بالمستند: المطبوعة لا تعرض «متوازن» (حقل محذوف)،
  ///    أما هنا فهو قبل الإرسال ما يمنع قيداً يرفضه الخادم.
  /// ── The balance readout belongs to the editor, not to the document: the printed sheet
  ///    carries no «balanced» field (it was removed), while here it is what stops the user
  ///    from sending an entry the server would refuse.
  Widget _totalsCard(EntryTotals totals) => _card(
    title: 'المجاميع',
    icon: Icons.calculate_outlined,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: _totalCell('إجمالي المدين', totals.debit)),
            const SizedBox(width: 10),
            Expanded(child: _totalCell('إجمالي الدائن', totals.credit)),
            const SizedBox(width: 10),
            Expanded(child: _balanceCell(totals)),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'المعادل المحلي: مدين ${financeNumber(totals.debit)} — '
          'دائن ${financeNumber(totals.credit)}',
          softWrap: true,
          style: TextStyle(fontSize: 11, color: AppColors.textMuted),
        ),
      ],
    ),
  );

  /// خانة التوازن: أخضر عند التوازن وأحمر مع الفرق عند الاختلال
  /// The balance slot: green when balanced, red with the difference when it is not.
  Widget _balanceCell(EntryTotals totals) {
    final balanced = totals.isBalanced;
    final color = balanced ? AppColors.success : AppColors.error;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          balanced ? 'التوازن' : 'الفرق',
          style: TextStyle(fontSize: 10, color: AppColors.textMuted),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            balanced ? 'متوازن' : financeNumber(totals.difference),
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  /// خانة مبلغ في بطاقة المجاميع: عنوان صغير فوق رقم لا يتجاوز مكانه
  /// One money slot in the totals card: a small caption above a figure that never outgrows it.
  Widget _totalCell(String label, double value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
      const SizedBox(height: 2),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          financeNumber(value),
          textDirection: TextDirection.ltr,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.primary,
          ),
        ),
      ),
    ],
  );

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1900),
      lastDate: DateTime(2199, 12, 31),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  /// «موازنة السطر الأخير»: يضع الفرق على السطر الأخير في الجهة الناقصة
  /// «Balance the last line»: places the difference on its missing side.
  void _balanceByCounterpart() {
    if (_lines.isEmpty) return;
    final totals = _data.totals;
    final difference = financeRound(totals.debit - totals.credit);
    if (difference.abs() <= 0.01) return;
    final last = _lines.last;

    // الفرق محسوب بالمعادل المحلي، فلا يُلقى على حساب بعملة أجنبية بلا قسمة على سعرها
    // The difference is a local equivalent, so it is never dropped onto a foreign-currency
    // line without dividing by its rate.
    if ((last.account?.curNo ?? 1) != 1) {
      setState(
        () => _error = 'موازنة السطر الأخير تعمل على حساب محلي فقط — اختر حساباً محلياً أو أدخل المبلغ يدوياً',
      );
      return;
    }

    final draft = last.toDraft();
    setState(() {
      last.update(
        draft.copyWith(
          debit: difference > 0 ? 0 : -difference,
          credit: difference > 0 ? difference : 0,
        ),
      );
      _error = null;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final data = _data;
    final error = data.validationError;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await ref
        .read(financeMutationsProvider.notifier)
        .saveEntry(data, existing: widget.existing);
    if (!mounted) return;
    setState(() => _saving = false);
    final failure = ref.read(financeMutationsProvider).error;
    if (result != null) {
      Navigator.pop(context, true);
    } else if (failure != null) {
      setState(() => _error = failure.toString());
    }
  }
}

/// مسودة سطر قابلة للتعديل: بياناتها وحدها — نصوص الحقول تعيش في محرّرها
/// An editable line draft: its values only — the field text lives in its editor.
class _LineDraft {
  _LineDraft({
    required this.id,
    this.account,
    this.debit = 0,
    this.credit = 0,
    this.price = 1,
    this.seqPrice,
    this.subDetails = '',
    this.custNo,
    this.custName,
  });

  factory _LineDraft.empty(int id) => _LineDraft(id: id);

  factory _LineDraft.from(EntryLineDraft draft, int id) => _LineDraft(
    id: id,
    account: draft.account,
    debit: draft.debit,
    credit: draft.credit,
    price: draft.price,
    seqPrice: draft.seqPrice,
    subDetails: draft.subDetails,
    custNo: draft.custNo,
    custName: draft.custName,
  );

  final int id;
  FinanceAccount? account;
  double debit;
  double credit;
  double price;
  int? seqPrice;
  String subDetails;
  int? custNo;
  String? custName;

  EntryLineDraft toDraft() => EntryLineDraft(
    account: account,
    debit: debit,
    credit: credit,
    price: price,
    seqPrice: seqPrice,
    subDetails: subDetails,
    custNo: custNo,
    custName: custName,
  );

  void update(EntryLineDraft draft) {
    account = draft.account;
    debit = draft.debit;
    credit = draft.credit;
    price = draft.price;
    seqPrice = draft.seqPrice;
    subDetails = draft.subDetails;
    custNo = draft.custNo;
    custName = draft.custName;
  }
}

/// محرّر سطر واحد: الحساب، العملة، المدين/الدائن، البيان الفرعي، رقم العميل
/// One line editor: account, currency, debit/credit, sub-details, customer number.
class _LineTile extends StatefulWidget {
  final EntryLineDraft draft;
  final FinanceReference reference;
  final bool canRemove;
  final bool enabled;
  final ValueChanged<EntryLineDraft> onChanged;
  final VoidCallback onRemove;
  const _LineTile({
    required this.draft,
    required this.reference,
    required this.canRemove,
    required this.enabled,
    required this.onChanged,
    required this.onRemove,
  });

  @override
  State<_LineTile> createState() => _LineTileState();
}

class _LineTileState extends State<_LineTile> {
  late EntryLineDraft _draft = widget.draft;
  late final _debit = TextEditingController(text: _text(widget.draft.debit));
  late final _credit = TextEditingController(text: _text(widget.draft.credit));
  late final _sub = TextEditingController(text: widget.draft.subDetails);
  late final _cust = TextEditingController(
    text: widget.draft.custNo == null ? '' : '${widget.draft.custNo}',
  );

  /// صفر يُعرض فراغاً: «0» في حقل مدين تُقرأ كقيد بمبلغ صفر لا كحقل غير مستخدم
  /// Zero shows as empty: a «0» in a debit field reads as a zero entry, not an unused field.
  static String _text(double value) {
    if (value == 0) return '';

    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toStringAsFixed(2);
  }

  @override
  void didUpdateWidget(covariant _LineTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    // تغيير خارجي (كموازنة السطر الأخير) يجب أن يظهر في الحقول؛ وإن كان التغيير صادراً عن
    // هذا المحرّر نفسه فالـ draft المحلي مطابق بالفعل ولا يُلمس مؤشر الكتابة.
    // An external change (the balance action) must reach the fields; a change this editor made
    // already matches the local draft, so the caret is never disturbed.
    final next = widget.draft;
    if (next.debit != _draft.debit || next.credit != _draft.credit) {
      _debit.text = _text(next.debit);
      _credit.text = _text(next.credit);
    }
    if (next.subDetails != _draft.subDetails) _sub.text = next.subDetails;
    if (next.custNo != _draft.custNo) {
      _cust.text = next.custNo == null ? '' : '${next.custNo}';
    }
    _draft = next;
  }

  @override
  void dispose() {
    _debit.dispose();
    _credit.dispose();
    _sub.dispose();
    _cust.dispose();
    super.dispose();
  }

  void _emit(EntryLineDraft next) {
    setState(() => _draft = next);
    widget.onChanged(next);
  }

  Future<void> _pickAccount() async {
    final account = await showFinanceAccountPicker(context);
    if (account == null || !mounted) return;
    final currency = widget.reference.currency(account.curNo);
    _emit(
      _draft.copyWith(
        account: () => account,
        price: currency?.price ?? 1,
        seqPrice: () => account.curNo == 1 ? null : currency?.seqPrice,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final account = _draft.account;
    final foreign = account != null && account.curNo != 1;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle.withValues(alpha: .55),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: widget.enabled ? _pickAccount : null,
                  icon: const Icon(Icons.account_tree_outlined, size: 16),
                  label: Text(
                    account == null
                        ? 'اختيار الحساب'
                        : '${account.accNo} — ${account.accName}',
                    softWrap: true,
                    textAlign: TextAlign.start,
                  ),
                ),
              ),
              if (widget.canRemove)
                IconButton(
                  tooltip: 'حذف السطر',
                  onPressed: widget.enabled ? widget.onRemove : null,
                  icon: const Icon(Icons.remove_circle_outline),
                  color: AppColors.error,
                ),
            ],
          ),
          if (account != null) ...[
            const SizedBox(height: 4),
            Text(
              'العملة: ${account.curName.isEmpty ? account.curNo : account.curName}'
              '${foreign ? ' — سعر الصرف: ${financeNumber(_draft.price)}' : ''}',
              softWrap: true,
              style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
            ),
            if (foreign && _draft.seqPrice == null) ...[
              const SizedBox(height: 2),
              Text(
                'لا يوجد سعر صرف مسجّل لهذه العملة — أضفه من شاشة العملات أولاً',
                softWrap: true,
                style: TextStyle(fontSize: 10.5, color: AppColors.error),
              ),
            ],
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _debit,
                  enabled: widget.enabled,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'مدين',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) {
                    final number = double.tryParse(value.trim()) ?? 0;
                    if (number > 0) {
                      _credit.clear();
                      _emit(_draft.copyWith(debit: number, credit: 0));
                    } else {
                      _emit(_draft.copyWith(debit: 0));
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _credit,
                  enabled: widget.enabled,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'دائن',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) {
                    final number = double.tryParse(value.trim()) ?? 0;
                    if (number > 0) {
                      _debit.clear();
                      _emit(_draft.copyWith(debit: 0, credit: number));
                    } else {
                      _emit(_draft.copyWith(credit: 0));
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _sub,
                  enabled: widget.enabled,
                  maxLength: 200,
                  decoration: const InputDecoration(
                    labelText: 'البيان الفرعي',
                    isDense: true,
                    counterText: '',
                    border: OutlineInputBorder(),
                  ),
                  onChanged:
                      (value) => _emit(_draft.copyWith(subDetails: value)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _cust,
                  enabled: widget.enabled,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'رقم العميل',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) {
                    final number = int.tryParse(value.trim());
                    _emit(
                      _draft.copyWith(
                        custNo:
                            () => number != null && number > 0 ? number : null,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
