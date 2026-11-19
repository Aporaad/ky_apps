import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../data/models/finance_form_models.dart';
import '../../data/models/finance_parse.dart';
import '../../data/models/finance_reference_model.dart';
import '../../data/models/voucher_model.dart';
import '../providers/finance_providers.dart';
import '../widgets/account_picker_sheet.dart';

/// نموذج السند: قبض أو صرف، نقدي أو بنكي، مفرد أو متعدد، مع تفقيط حيّ
/// The voucher form: receipt or payment, cash or bank, single or multi, with live tafkeet.
///
/// ── «المتعدد» ليس نوعاً جديداً: هو سند لقيده أكثر من سطر مقابل. المفتاح هنا يفتح جدول
///    السطور ويسمح بالإضافة، وغلقه يُبقي سطراً واحداً — والقرار الحقيقي يُقرأ من القيد نفسه.
/// ── «Multi» is not a new kind: it is a voucher whose entry has more than one counter line.
///    The switch opens the line table and allows additions; turning it off keeps a single line —
///    and the real classification is read from the entry itself.
///
/// ── عملة السند هي عملة الصندوق/البنك لا اختياراً مستقلاً، فحقول السطور تتبعها.
/// ── The voucher currency is the box/bank's own, never an independent choice, so the line fields
///    follow it.
class VoucherFormScreen extends ConsumerStatefulWidget {
  final VoucherDirection direction;
  final VoucherSource? source;
  final VoucherKey? existing;
  const VoucherFormScreen({
    super.key,
    required this.direction,
    this.source,
    this.existing,
  });

  bool get isEdit => existing != null;

  @override
  ConsumerState<VoucherFormScreen> createState() => _VoucherFormScreenState();
}

class _VoucherFormScreenState extends ConsumerState<VoucherFormScreen> {
  final _details = TextEditingController();
  final _manualNo = TextEditingController();
  final _telNo = TextEditingController();
  final _cheqNo = TextEditingController();
  final _bankName = TextEditingController();
  final _nameInCheq = TextEditingController();
  final List<_VoucherLineDraft> _lines = [];

  late VoucherSource _source = widget.existing?.source ?? widget.source ?? VoucherSource.cash;
  DateTime _date = DateTime.now();
  DateTime? _cheqDate;
  int _cheqType = 1;
  FinanceAccount? _box;
  double _price = 1;
  int? _seqPrice;
  bool _multi = false;
  bool _saving = false;
  bool _bootstrapped = false;
  String? _error;
  int _nextLineId = 0;

  @override
  void dispose() {
    _details.dispose();
    _manualNo.dispose();
    _telNo.dispose();
    _cheqNo.dispose();
    _bankName.dispose();
    _nameInCheq.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reference = ref.watch(financeReferenceProvider);
    final detail =
        widget.existing == null
            ? null
            : ref.watch(voucherDetailProvider(widget.existing!));

    if (detail != null) {
      return detail.when(
        loading: () => _shell(const Center(child: CircularProgressIndicator())),
        error:
            (error, _) => _shell(
              _errorState(
                error,
                () => ref.invalidate(voucherDetailProvider(widget.existing!)),
              ),
            ),
        data:
            (voucher) => voucher.summary.isEditable
                ? reference.when(
                  loading: () => _shell(_loading()),
                  error:
                      (error, _) => _shell(
                        _errorState(
                          error,
                          () => ref.invalidate(financeReferenceProvider),
                        ),
                      ),
                  data: (ref0) => _form(ref0, voucher),
                )
                : _shell(
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'هذا السند غير قابل للتعديل — للعرض فقط',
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
    if (widget.isEdit) {
      return 'تعديل ${widget.direction.label} ${_source.label} '
          '${widget.existing!.no}/${widget.existing!.year}';
    }

    return '${widget.direction.label} ${_source.label} جديد';
  }

  Widget _loading() => const Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircularProgressIndicator(),
        SizedBox(height: 12),
        Text('جارٍ تحميل نموذج السند...'),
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

  /// تهيئة النموذج مرة واحدة: القيم الافتراضية للسند الجديد أو بيانات السند القائم
  /// Initialise once: defaults for a new voucher, or the existing voucher's own values.
  void _bootstrap(FinanceReference reference, VoucherDetail? detail) {
    if (_bootstrapped) return;
    _bootstrapped = true;

    if (detail != null) {
      final data = VoucherFormData.fromDetail(detail);
      _source = data.source;
      _date = data.date;
      _details.text = data.details;
      _box = data.box;
      _price = data.price;
      _seqPrice = data.seqPrice;
      _cheqNo.text = data.cheqNo;
      _bankName.text = data.bankName;
      _nameInCheq.text = data.nameInCheq;
      _cheqDate = data.cheqDate;
      _cheqType = data.cheqType;
      if (data.manualNo != null) _manualNo.text = '${data.manualNo}';
      _telNo.text = data.telNo;
      _multi = data.lines.length > 1;
      for (final line in data.lines) {
        _lines.add(_VoucherLineDraft.from(line, _nextLineId++));
      }
    } else {
      final today = reference.today ?? DateTime.now();
      _date = DateTime(today.year, today.month, today.day);
      _lines.add(_VoucherLineDraft.empty(_nextLineId++));
    }
    _assignDefaultBox(reference);
  }

  /// الصندوق الافتراضي من `CASH_ACC` — يُختار تلقائياً في السند الجديد
  /// The default box from `CASH_ACC` — selected automatically on a new voucher.
  void _assignDefaultBox(FinanceReference reference) {
    if (_box != null) return;
    final accNo =
        _source == VoucherSource.cash
            ? reference.defaultCash
            : reference.defaultBank;
    if (accNo == null) return;
    for (final box in reference.boxes) {
      if (box.accNo == accNo && box.boxKind == _source.name) {
        _box = box;
        _price = reference.currency(box.curNo)?.price ?? 1;
        _seqPrice = box.curNo == 1 ? null : reference.currency(box.curNo)?.seqPrice;
        return;
      }
    }
  }

  VoucherFormData get _data => VoucherFormData(
    direction: widget.direction,
    source: _source,
    date: _date,
    details: _details.text,
    box: _box,
    price: _price,
    seqPrice: _seqPrice,
    manualNo: int.tryParse(_manualNo.text.trim()),
    telNo: _telNo.text.trim(),
    cheqNo: _cheqNo.text,
    bankName: _bankName.text,
    cheqDate: _cheqDate,
    cheqType: _cheqType,
    nameInCheq: _nameInCheq.text,
    lines: [for (final line in _lines) line.toDraft()],
  );

  Widget _form(FinanceReference reference, VoucherDetail? detail) {
    _bootstrap(reference, detail);
    final data = _data;
    final limit = data.detailsLimit;
    final bank = _source == VoucherSource.bank;
    // مزوّد الطفرات autoDispose: مراقبته هنا تُبقيه حيّاً حتى نهاية الحفظ،
    // وبدونها يُغلق فور القراءة فيعود الحفظ بلا نتيجة ولا رسالة.
    // The mutations provider is autoDispose: watching it here keeps it alive until the
    // save finishes; without it the provider closes right after being read and the save
    // returns with neither a result nor a message.
    final busy = _saving || ref.watch(financeMutationsProvider).isLoading;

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
            title: 'بيانات السند',
            icon: Icons.receipt_long_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!widget.isEdit)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SegmentedButton<VoucherSource>(
                      segments: const [
                        ButtonSegment(
                          value: VoucherSource.cash,
                          label: Text('نقدي'),
                          icon: Icon(Icons.payments_outlined, size: 16),
                        ),
                        ButtonSegment(
                          value: VoucherSource.bank,
                          label: Text('بنكي'),
                          icon: Icon(Icons.account_balance_outlined, size: 16),
                        ),
                      ],
                      selected: {_source},
                      onSelectionChanged: (value) => _switchSource(value.first),
                    ),
                  ),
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
                    FilledButton.tonalIcon(
                      onPressed: busy ? null : () => _pickBox(reference),
                      icon: Icon(
                        bank
                            ? Icons.account_balance_outlined
                            : Icons.payments_outlined,
                        size: 18,
                      ),
                      label: Text(
                        _box == null
                            ? (bank ? 'اختيار البنك' : 'اختيار الصندوق')
                            : '${_box!.accNo} — ${_box!.accName}',
                      ),
                    ),
                    FilterChip(
                      label: const Text('سند متعدد'),
                      selected: _multi,
                      onSelected: busy ? null : (value) => _toggleMulti(value),
                    ),
                  ],
                ),
                if (_box != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'العملة: ${_box!.curName.isEmpty ? _box!.curNo : _box!.curName}'
                    '${_box!.curNo == 1 ? '' : ' — سعر الصرف: ${financeNumber(_price)}'}',
                    softWrap: true,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                  if (_box!.curNo != 1 && _seqPrice == null)
                    Text(
                      'لا يوجد سعر صرف مسجّل لعملة الصندوق — أضفه من شاشة العملات أولاً',
                      softWrap: true,
                      style: TextStyle(fontSize: 10.5, color: AppColors.error),
                    ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _details,
                  maxLength: limit,
                  maxLines: 2,
                  minLines: 1,
                  onChanged: (_) => setState(() => _error = null),
                  decoration: InputDecoration(
                    labelText: 'بيان السند',
                    helperText: 'حتى $limit حرفاً',
                    border: const OutlineInputBorder(),
                    counterText: '${_details.text.characters.length} / $limit',
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    SizedBox(
                      width: 170,
                      child: TextField(
                        controller: _manualNo,
                        enabled: !busy && _source == VoucherSource.cash,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(
                          labelText: 'رقم السند اليدوي',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    if (_source == VoucherSource.cash &&
                        widget.direction == VoucherDirection.receipt)
                      SizedBox(
                        width: 170,
                        child: TextField(
                          controller: _telNo,
                          enabled: !busy,
                          keyboardType: TextInputType.phone,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(9),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'هاتف المستلم',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (bank) ...[
            const SizedBox(height: 12),
            _card(
              title: 'بيانات الشيك / الحوالة',
              icon: Icons.account_balance_wallet_outlined,
              child: Column(
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      SizedBox(
                        width: 190,
                        child: TextField(
                          controller: _cheqNo,
                          enabled: !busy,
                          maxLength: 20,
                          decoration: const InputDecoration(
                            labelText: 'رقم الحوالة / الشيك',
                            isDense: true,
                            counterText: '',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 220,
                        child: TextField(
                          controller: _bankName,
                          enabled: !busy,
                          maxLength: 100,
                          decoration: const InputDecoration(
                            labelText: 'اسم البنك',
                            isDense: true,
                            counterText: '',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 220,
                        child: TextField(
                          controller: _nameInCheq,
                          enabled: !busy,
                          maxLength: 100,
                          decoration: const InputDecoration(
                            labelText: 'الاسم في الشيك',
                            isDense: true,
                            counterText: '',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: busy ? null : _pickCheqDate,
                        icon: const Icon(Icons.event_outlined, size: 18),
                        label: Text(
                          'تاريخ الشيك: ${financeDisplayDate(_cheqDate ?? _date)}',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Wrap(
                      spacing: 8,
                      children: [
                        for (final type in reference.chequeTypes)
                          ChoiceChip(
                            label: Text(type.label),
                            selected: _cheqType == type.value,
                            onSelected:
                                busy
                                    ? null
                                    : (_) =>
                                        setState(() => _cheqType = type.value),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          _card(
            title: _multi
                ? 'الحسابات المقابلة (${_lines.length})'
                : 'الحساب المقابل',
            icon: Icons.account_tree_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final line in _lines)
                  Padding(
                    key: ValueKey(line.id),
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _VoucherLineTile(
                      draft: line.toDraft(),
                      reference: reference,
                      currency: _box?.curNo ?? reference.localCurrency,
                      canRemove: _multi && _lines.length > 1,
                      enabled: !busy,
                      onChanged: (draft) => setState(() => line.update(draft)),
                      onRemove: () => setState(() => _lines.remove(line)),
                    ),
                  ),
                if (_multi)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: OutlinedButton.icon(
                      onPressed:
                          busy || _lines.length >= reference.maxLines - 1
                              ? null
                              : () => setState(
                                () => _lines.add(
                                  _VoucherLineDraft.empty(_nextLineId++),
                                ),
                              ),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('إضافة حساب'),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _totalsCard(data),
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
                    ? '${widget.direction.module}.update'
                    : '${widget.direction.module}.create',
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
              label: Text(widget.isEdit ? 'حفظ التعديل' : 'حفظ السند'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }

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

  /// المجاميع والتفقيط الحيّ — يتغيّر مع كل مبلغ يُكتب
  /// Totals and live tafkeet — updated with every amount typed.
  Widget _totalsCard(VoucherFormData data) => _card(
    title: 'المبلغ والتفقيط',
    icon: Icons.calculate_outlined,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('إجمالي السند'),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${financeNumber(data.total)}'
                  '${_box?.curName == null || _box!.curName.isEmpty ? '' : ' ${_box!.curName}'}',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // التفقيط الحيّ أثناء التحرير: عنوان صغير فوق نص يلتف كاملاً بلا قصّ
        // The live amount-in-words while editing: a small caption over text that wraps whole.
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'المبلغ كتابةً',
              style: TextStyle(fontSize: 10, color: AppColors.textMuted),
            ),
            const SizedBox(height: 2),
            Text(
              data.amountWords.isEmpty ? '—' : data.amountWords,
              softWrap: true,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                height: 1.4,
              ),
            ),
          ],
        ),
      ],
    ),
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

  Future<void> _pickCheqDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _cheqDate ?? _date,
      firstDate: DateTime(1900),
      lastDate: DateTime(2199, 12, 31),
    );
    if (picked != null && mounted) setState(() => _cheqDate = picked);
  }

  /// تبديل المصدر: يفرغ الصندوق لأن حساباً نقدياً لا يصلح لسند بنكي والعكس
  /// Switching source clears the box: a cash account cannot serve a bank voucher and vice versa.
  void _switchSource(VoucherSource source) {
    setState(() {
      _source = source;
      _box = null;
      _price = 1;
      _seqPrice = null;
      _error = null;
    });
  }

  void _toggleMulti(bool value) {
    setState(() {
      _multi = value;
      if (!value && _lines.length > 1) {
        final keep = _lines.first;
        _lines
          ..clear()
          ..add(keep);
      }
    });
  }

  Future<void> _pickBox(FinanceReference reference) async {
    final boxes =
        reference.boxes
            .where((box) => box.boxKind == _source.name)
            .toList(growable: false);
    if (boxes.isEmpty) {
      _message(
        _source == VoucherSource.cash
            ? 'لا توجد صناديق نقدية معرّفة'
            : 'لا توجد حسابات بنكية معرّفة',
      );
      return;
    }
    final selected = await showModalBottomSheet<FinanceAccount>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      builder:
          (sheetContext) => SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * .6,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    _source == VoucherSource.cash ? 'اختيار الصندوق' : 'اختيار البنك',
                    style: Theme.of(sheetContext).textTheme.titleLarge,
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    itemCount: boxes.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder:
                        (context, index) => ListTile(
                          title: Text(boxes[index].accName, softWrap: true),
                          subtitle: Text(
                            '${boxes[index].accNo} · ${boxes[index].curName}',
                            softWrap: true,
                          ),
                          onTap: () => Navigator.pop(context, boxes[index]),
                        ),
                  ),
                ),
              ],
            ),
          ),
    );
    if (selected == null || !mounted) return;
    final currency = reference.currency(selected.curNo);
    setState(() {
      _box = FinanceAccount(
        accNo: selected.accNo,
        accName: selected.accName,
        curNo: selected.curNo,
        curName: selected.curName,
        boxKind: _source.name,
      );
      _price = currency?.price ?? 1;
      _seqPrice = selected.curNo == 1 ? null : currency?.seqPrice;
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
        .saveVoucher(data, existing: widget.existing);
    if (!mounted) return;
    setState(() => _saving = false);
    final failure = ref.read(financeMutationsProvider).error;
    if (result != null) {
      Navigator.pop(context, true);
    } else if (failure != null) {
      setState(() => _error = failure.toString());
    }
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

/// مسودة سطر سند: الحساب والمبلغ والبيان الفرعي ورقم العميل
/// A voucher line draft: account, amount, sub-details and customer number.
class _VoucherLineDraft {
  _VoucherLineDraft({
    required this.id,
    this.account,
    this.amount = 0,
    this.subDetails = '',
    this.custNo,
    this.custName,
  });

  factory _VoucherLineDraft.empty(int id) => _VoucherLineDraft(id: id);

  factory _VoucherLineDraft.from(VoucherLineDraft draft, int id) =>
      _VoucherLineDraft(
        id: id,
        account: draft.account,
        amount: draft.amount,
        subDetails: draft.subDetails,
        custNo: draft.custNo,
        custName: draft.custName,
      );

  final int id;
  FinanceAccount? account;
  double amount;
  String subDetails;
  int? custNo;
  String? custName;

  VoucherLineDraft toDraft() => VoucherLineDraft(
    account: account,
    amount: amount,
    subDetails: subDetails,
    custNo: custNo,
    custName: custName,
  );

  void update(VoucherLineDraft draft) {
    account = draft.account;
    amount = draft.amount;
    subDetails = draft.subDetails;
    custNo = draft.custNo;
    custName = draft.custName;
  }
}

/// محرّر سطر سند واحد: الحساب، المبلغ، البيان الفرعي، رقم العميل
/// One voucher line editor: account, amount, sub-details, customer number.
class _VoucherLineTile extends StatefulWidget {
  final VoucherLineDraft draft;
  final FinanceReference reference;
  final int currency;
  final bool canRemove;
  final bool enabled;
  final ValueChanged<VoucherLineDraft> onChanged;
  final VoidCallback onRemove;
  const _VoucherLineTile({
    required this.draft,
    required this.reference,
    required this.currency,
    required this.canRemove,
    required this.enabled,
    required this.onChanged,
    required this.onRemove,
  });

  @override
  State<_VoucherLineTile> createState() => _VoucherLineTileState();
}

class _VoucherLineTileState extends State<_VoucherLineTile> {
  late VoucherLineDraft _draft = widget.draft;
  late final _amount = TextEditingController(
    text:
        widget.draft.amount == 0
            ? ''
            : (widget.draft.amount == widget.draft.amount.roundToDouble()
                ? widget.draft.amount.toInt().toString()
                : widget.draft.amount.toStringAsFixed(2)),
  );
  late final _sub = TextEditingController(text: widget.draft.subDetails);
  late final _cust = TextEditingController(
    text: widget.draft.custNo == null ? '' : '${widget.draft.custNo}',
  );

  @override
  void didUpdateWidget(covariant _VoucherLineTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.draft;
    if (next.amount != _draft.amount) {
      _amount.text =
          next.amount == 0
              ? ''
              : (next.amount == next.amount.roundToDouble()
                  ? next.amount.toInt().toString()
                  : next.amount.toStringAsFixed(2));
    }
    if (next.subDetails != _draft.subDetails) _sub.text = next.subDetails;
    if (next.custNo != _draft.custNo) {
      _cust.text = next.custNo == null ? '' : '${next.custNo}';
    }
    _draft = next;
  }

  @override
  void dispose() {
    _amount.dispose();
    _sub.dispose();
    _cust.dispose();
    super.dispose();
  }

  void _emit(VoucherLineDraft next) {
    setState(() => _draft = next);
    widget.onChanged(next);
  }

  Future<void> _pickAccount() async {
    final account = await showFinanceAccountPicker(context);
    if (account == null || !mounted) return;
    // العملة تُفحص عند الحفظ أيضاً، وهنا تُنبَّه فوراً لأن الخادم يرفضها بعد الإرسال
    // The currency is checked on save too; flagging it now avoids a server refusal after sending.
    if (account.curNo != 1 && account.curNo != widget.currency) {
      _showCurrencyWarning(account);
    }
    _emit(_draft.copyWith(account: () => account));
  }

  void _showCurrencyWarning(FinanceAccount account) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'عملة الحساب ${account.curName} تختلف عن عملة السند — '
          'اختر حساباً محلياً أو بعملة السند',
          softWrap: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final account = _draft.account;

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
                  tooltip: 'حذف الحساب',
                  onPressed: widget.enabled ? widget.onRemove : null,
                  icon: const Icon(Icons.remove_circle_outline),
                  color: AppColors.error,
                ),
            ],
          ),
          if (account != null) ...[
            const SizedBox(height: 4),
            Text(
              'العملة: ${account.curName.isEmpty ? account.curNo : account.curName}',
              softWrap: true,
              style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _amount,
                  enabled: widget.enabled,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'المبلغ',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) {
                    _emit(
                      _draft.copyWith(
                        amount: double.tryParse(value.trim()) ?? 0,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 8),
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
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: 170,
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
                    custNo: () => number != null && number > 0 ? number : null,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
