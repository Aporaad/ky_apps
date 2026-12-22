import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/arabic_number_words.dart';
import '../../data/models/finance_document_key.dart';
import '../../data/models/finance_reference_model.dart';
import '../../data/models/worker_account_model.dart';
import '../providers/finance_providers.dart';
import '../widgets/cash_box_picker_dialog.dart';
import '../../data/repositories/finance_repository.dart';
import '../widgets/worker_account_picker_dialog.dart';
import 'worker_withdrawal_view_screen.dart';

class WorkerWithdrawalFormScreen extends ConsumerStatefulWidget {
  final VoucherKey? existing;
  final ValueNotifier<bool>? sharedSaving;
  final VoidCallback? onFinished;
  final ValueChanged<bool>? onDirtyChanged;
  const WorkerWithdrawalFormScreen({
    super.key,
    this.existing,
    this.sharedSaving,
    this.onFinished,
    this.onDirtyChanged,
  });

  @override
  ConsumerState<WorkerWithdrawalFormScreen> createState() =>
      _WorkerWithdrawalFormScreenState();
}

class _WorkerWithdrawalFormScreenState
    extends ConsumerState<WorkerWithdrawalFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _details = TextEditingController();
  final _amountFocus = FocusNode();
  final _detailsFocus = FocusNode();

  WorkerAccount? _worker;
  int? _boxAccNo;
  bool _saving = false;
  bool _autoOpenedWorkerPicker = false;
  bool _prefilled = false;

  @override
  void dispose() {
    _amount.dispose();
    _details.dispose();
    _amountFocus.dispose();
    _detailsFocus.dispose();
    super.dispose();
  }

  double get _amountValue =>
      double.tryParse(_amount.text.trim().replaceAll(',', '.')) ?? 0;

  void _markDirty() => widget.onDirtyChanged?.call(
    _amount.text.trim().isNotEmpty ||
        _details.text.trim().isNotEmpty ||
        _worker != null,
  );

  String _todayFormatted() {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Future<void> _pickWorker(List<WorkerAccount> items) async {
    final picked = await showWorkerAccountPickerDialog(
      context,
      items: items,
      selected: _worker,
    );
    if (!mounted || picked == null) return;
    setState(() => _worker = picked);
    if (widget.existing == null) {
      final autoDetails = 'سلف العاملين ${picked.workerName} ';
      _details.text = autoDetails;
      _details.selection = TextSelection.collapsed(offset: autoDetails.length);
    }
    _markDirty();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) FocusScope.of(context).requestFocus(_amountFocus);
    });
  }

  Future<void> _pickBox(List<FinanceAccount> boxes) async {
    final picked = await showCashBoxPickerDialog(
      context,
      boxes: boxes,
      selectedAccNo: _boxAccNo,
    );
    if (!mounted || picked == null) return;
    setState(() => _boxAccNo = picked.accNo);
    _markDirty();
  }

  Future<void> _confirmAndSave(FinanceAccount? selectedBox) async {
    if (_saving || (widget.sharedSaving?.value ?? false)) return;
    if (_worker == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى اختيار حساب الموظف أولاً')),
      );
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false) || _boxAccNo == null) {
      return;
    }

    final boxCurrency =
        (selectedBox?.curName.trim().isNotEmpty ?? false)
            ? selectedBox!.curName
            : '—';

    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Row(
              children: [
                Icon(Icons.check_circle_outline, color: AppColors.primary),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'تأكيد حفظ المسحوبة',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ConfirmRow(
                    label: 'الموظف',
                    value: '${_worker!.workerName} (${_worker!.accNo})',
                  ),
                  _ConfirmRow(
                    label: 'الصندوق',
                    value:
                        selectedBox != null
                            ? '${selectedBox.accName} (${selectedBox.accNo})'
                            : '$_boxAccNo',
                  ),
                  _ConfirmRow(
                    label: 'المبلغ',
                    value: '${_amountValue.toStringAsFixed(2)} $boxCurrency',
                  ),
                  _ConfirmRow(label: 'البيان', value: _details.text.trim()),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('تعديل'),
              ),
              FilledButton.icon(
                onPressed: () => Navigator.pop(ctx, true),
                icon: const Icon(Icons.save),
                label: const Text('تأكيد وحفظ'),
              ),
            ],
          ),
    );

    if (confirmed == true && mounted) {
      await _save();
    }
  }

  Future<void> _showSuccessDialog(VoucherKey key, {bool isEdit = false}) async {
    await showDialog<void>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Row(
              children: [
                Icon(Icons.verified_rounded, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isEdit ? 'تم تعديل السند بنجاح' : 'تم إنشاء السند بنجاح',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            content: Text(
              isEdit
                  ? 'تم تحديث مسحوبة العامل برقم السند: ${key.no}/${key.year}'
                  : 'تم حفظ مسحوبة العامل برقم السند: ${key.no}/${key.year}',
            ),
            actions: [
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) => WorkerWithdrawalViewScreen(
                            no: key.no,
                            year: key.year,
                          ),
                    ),
                  );
                },
                icon: const Icon(Icons.receipt_long),
                label: const Text('عرض السند'),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) => WorkerWithdrawalViewScreen(
                            no: key.no,
                            year: key.year,
                            initialTemplate: FinanceDocumentTemplate.entry,
                          ),
                    ),
                  );
                },
                icon: const Icon(Icons.menu_book),
                label: const Text('عرض القيد'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(isEdit ? 'الرجوع للتعديل' : 'مسحوبة جديدة'),
              ),
            ],
          ),
    );
  }

  Future<void> _save() async {
    if (_saving || (widget.sharedSaving?.value ?? false)) return;
    if (!(_formKey.currentState?.validate() ?? false) ||
        _worker == null ||
        _boxAccNo == null) {
      return;
    }
    setState(() => _saving = true);
    widget.sharedSaving?.value = true;
    final token = CancelToken();
    try {
      final key = await ref
          .read(financeRepositoryProvider)
          .saveWorkerWithdrawal(
            boxAccNo: _boxAccNo!,
            workerAccNo: _worker!.accNo,
            amount: _amountValue,
            details: _details.text,
            existing: widget.existing,
            cancelToken: token,
          );
      if (mounted) {
        ref.invalidate(workerWithdrawalsProvider);
        if (widget.existing != null) {
          ref.invalidate(
            workerWithdrawalDetailProvider((
              no: widget.existing!.no,
              year: widget.existing!.year,
            )),
          );
          widget.onDirtyChanged?.call(false);
          await _showSuccessDialog(key, isEdit: true);
        } else {
          widget.onDirtyChanged?.call(false);
          setState(() {
            _worker = null;
            _amount.clear();
            _details.clear();
          });
          await _showSuccessDialog(key);
        }
      }
      debugPrint('worker withdrawal saved: ${key.no}/${key.year}');
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      token.cancel();
      widget.sharedSaving?.value = false;
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final workers = ref.watch(financeWorkerAccountsProvider);
    final reference = ref.watch(financeReferenceProvider);
    final existingDetail =
        widget.existing != null
            ? ref.watch(
              workerWithdrawalDetailProvider((
                no: widget.existing!.no,
                year: widget.existing!.year,
              )),
            )
            : null;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          widget.existing != null
              ? 'تعديل مسحوبة #${widget.existing!.no}/${widget.existing!.year}'
              : 'مسحوبة عاملية جديدة',
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: workers.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error:
                (error, _) => Center(
                  child: Text(
                    'تعذر جلب حسابات العاملين\n$error',
                    textAlign: TextAlign.center,
                  ),
                ),
            data:
                (items) => reference.when(
                  loading:
                      () => const Center(child: CircularProgressIndicator()),
                  error:
                      (error, _) => Center(
                        child: Text(
                          'تعذر جلب الصناديق\n$error',
                          textAlign: TextAlign.center,
                        ),
                      ),
                  data: (refData) {
                    if (existingDetail != null) {
                      if (existingDetail.isLoading && !_prefilled) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (existingDetail.hasError && !_prefilled) {
                        return Center(
                          child: Text(
                            'تعذر جلب بيانات المسحوبة\n${existingDetail.error}',
                            textAlign: TextAlign.center,
                          ),
                        );
                      }
                      final detail = existingDetail.asData?.value;
                      if (detail != null && !_prefilled) {
                        _prefilled = true;
                        final s = detail.summary;
                        _boxAccNo = s.boxAccNo;
                        _amount.text =
                            s.amount == s.amount.roundToDouble()
                                ? s.amount.toStringAsFixed(0)
                                : s.amount.toStringAsFixed(2);
                        _details.text = s.details;
                        final matched =
                            items.where((w) => w.accNo == s.accNo).firstOrNull;
                        _worker =
                            matched ??
                            WorkerAccount(
                              workerType: 'worker',
                              workerId: s.accNo ?? 0,
                              workerName: s.accName,
                              accNo: s.accNo ?? 0,
                              accName: s.accName,
                              balance: 0,
                              curNo: s.curNo,
                              curName: s.curName,
                            );
                      }
                    }

                    final boxes = refData.custodyBoxes;
                    _boxAccNo ??= (boxes.isNotEmpty ? boxes.first.accNo : null);
                    final selectedBox =
                        boxes.where((b) => b.accNo == _boxAccNo).firstOrNull;

                    if (widget.existing == null &&
                        !_autoOpenedWorkerPicker &&
                        _worker == null &&
                        items.isNotEmpty) {
                      _autoOpenedWorkerPicker = true;
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) _pickWorker(items);
                      });
                    }

                    final boxCurrency =
                        (selectedBox?.curName.trim().isNotEmpty ?? false)
                            ? selectedBox!.curName
                            : (selectedBox != null
                                ? 'رقم ${selectedBox.curNo}'
                                : '—');
                    final withdrawalsState = ref.watch(
                      workerWithdrawalsProvider,
                    );
                    final String voucherNo;
                    if (widget.existing != null) {
                      voucherNo =
                          '${widget.existing!.no}/${widget.existing!.year}';
                    } else if (withdrawalsState.items.isNotEmpty) {
                      final maxNo = withdrawalsState.items
                          .map((e) => e.key.no)
                          .reduce((a, b) => a > b ? a : b);
                      final year = withdrawalsState.items.first.key.year;
                      voucherNo = '${maxNo + 1}/$year';
                    } else {
                      voucherNo = '1/${DateTime.now().year}';
                    }

                    return Form(
                      key: _formKey,
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        shrinkWrap: true,
                        children: [
                          // 1. شريط المعلومات العلوي (صف واحد - القيم فقط)
                          _TopInfoBar(
                            voucherNo: voucherNo,
                            voucherType: 'سند صرف (مسحوبات عاملين)',
                            dateText: _todayFormatted(),
                            currencyText: boxCurrency,
                          ),
                          const SizedBox(height: 12),

                          // 2. بطاقة الصندوق + بطاقة الموظف
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final isWide = constraints.maxWidth >= 600;
                              final boxCard = _CashBoxCard(
                                box: selectedBox,
                                canChooseBox: boxes.isNotEmpty,
                                onPick: () => _pickBox(boxes),
                              );
                              final workerCard = _WorkerAccountCard(
                                worker: _worker,
                                onPick: () => _pickWorker(items),
                              );
                              if (isWide) {
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: boxCard),
                                    const SizedBox(width: 12),
                                    Expanded(child: workerCard),
                                  ],
                                );
                              }
                              return Column(
                                children: [
                                  boxCard,
                                  const SizedBox(height: 12),
                                  workerCard,
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 16),

                          // 3. حقلا المبلغ والبيان فقط للإدخال
                          Card(
                            elevation: 0,
                            color: AppColors.surface,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(
                                color: AppColors.primary.withValues(
                                  alpha: 0.15,
                                ),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  TextFormField(
                                    controller: _amount,
                                    focusNode: _amountFocus,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: 'المبلغ',
                                      prefixIcon: Icon(Icons.payments),
                                    ),
                                    onChanged: (_) {
                                      setState(() {});
                                      _markDirty();
                                    },
                                    onFieldSubmitted:
                                        (_) => FocusScope.of(
                                          context,
                                        ).requestFocus(_detailsFocus),
                                    validator:
                                        (_) =>
                                            _amountValue <= 0
                                                ? 'أدخل مبلغاً صحيحاً'
                                                : null,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    ' ${_amountValue > 0 ? ArabicNumberWords.amount(_amountValue) : '—'}',
                                    style:
                                        Theme.of(context).textTheme.bodyMedium,
                                  ),
                                  const SizedBox(height: 16),
                                  CallbackShortcuts(
                                    bindings: {
                                      const SingleActivator(
                                            LogicalKeyboardKey.tab,
                                          ):
                                          () => _confirmAndSave(selectedBox),
                                    },
                                    child: TextFormField(
                                      controller: _details,
                                      focusNode: _detailsFocus,
                                      minLines: 2,
                                      maxLines: 4,
                                      maxLength: 150,
                                      textInputAction: TextInputAction.done,
                                      decoration: const InputDecoration(
                                        labelText: 'البيان',
                                        prefixIcon: Icon(Icons.notes),
                                      ),
                                      validator:
                                          (value) =>
                                              value == null ||
                                                      value.trim().isEmpty
                                                  ? 'أدخل البيان'
                                                  : null,
                                      onChanged: (_) => _markDirty(),
                                      onFieldSubmitted:
                                          (_) => _confirmAndSave(selectedBox),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  FilledButton.icon(
                                    onPressed:
                                        _saving
                                            ? null
                                            : () =>
                                                _confirmAndSave(selectedBox),
                                    icon:
                                        _saving
                                            ? const SizedBox(
                                              width: 18,
                                              height: 18,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                            : const Icon(Icons.save),
                                    label: Text(
                                      _saving
                                          ? 'جارٍ الحفظ...'
                                          : 'حفظ المسحوبة',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
          ),
        ),
      ),
    );
  }
}

class _TopInfoBar extends StatelessWidget {
  final String voucherNo;
  final String voucherType;
  final String dateText;
  final String currencyText;

  const _TopInfoBar({
    required this.voucherNo,
    required this.voucherType,
    required this.dateText,
    required this.currencyText,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: AppColors.primary.withValues(alpha: 0.06),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: AppColors.primary.withValues(alpha: 0.18)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _InfoChip(
                icon: Icons.confirmation_number_outlined,
                value: voucherNo,
              ),
              const _BarDivider(),
              _InfoChip(icon: Icons.description_outlined, value: voucherType),
              const _BarDivider(),
              _InfoChip(icon: Icons.calendar_today_outlined, value: dateText),
              const _BarDivider(),
              _InfoChip(icon: Icons.currency_exchange, value: currencyText),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarDivider extends StatelessWidget {
  const _BarDivider();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Text(
        '•',
        style: TextStyle(color: AppColors.primary.withValues(alpha: 0.5)),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String value;

  const _InfoChip({required this.icon, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: AppColors.primary),
        const SizedBox(width: 5),
        Text(
          value,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

class _CashBoxCard extends StatelessWidget {
  final FinanceAccount? box;
  final bool canChooseBox;
  final VoidCallback onPick;

  const _CashBoxCard({
    required this.box,
    required this.canChooseBox,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final currency =
        box == null
            ? '—'
            : (box!.curName.trim().isNotEmpty
                ? box!.curName
                : 'رقم ${box!.curNo}');
    final balance =
        box?.balance != null ? box!.balance!.toStringAsFixed(2) : '—';

    return Card(
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: AppColors.primary.withValues(alpha: 0.15)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.account_balance_wallet,
                  color: AppColors.primary,
                  size: 18,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'بيانات الصندوق',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (canChooseBox)
                  TextButton.icon(
                    onPressed: onPick,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                    ),
                    icon: const Icon(Icons.swap_horiz, size: 16),
                    label: const Text('اختيار'),
                  ),
              ],
            ),
            const Divider(height: 10),
            _DetailRow(
              label: 'حساب الصندوق',
              value:
                  box != null
                      ? ((box!.boxName?.trim().isNotEmpty ?? false)
                          ? '${box!.boxName} — ${box!.accName} (${box!.accNo})'
                          : '${box!.accName} (${box!.accNo})')
                      : 'الصندوق الافتراضي',
            ),
            _DetailRow(label: 'عملة الصندوق', value: currency),
            _DetailRow(label: 'رصيد الصندوق', value: balance),
          ],
        ),
      ),
    );
  }
}

class _WorkerAccountCard extends StatelessWidget {
  final WorkerAccount? worker;
  final VoidCallback onPick;

  const _WorkerAccountCard({required this.worker, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final currency =
        worker == null
            ? '—'
            : ((worker!.curName?.trim().isNotEmpty ?? false)
                ? worker!.curName!
                : 'رقم ${worker!.curNo}');

    return Card(
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color:
              worker == null
                  ? AppColors.error.withValues(alpha: 0.45)
                  : AppColors.primary.withValues(alpha: 0.15),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onPick,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.person, color: AppColors.primary, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'بيانات الموظف',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: onPick,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                    ),
                    icon: const Icon(Icons.search, size: 16),
                    label: Text(worker == null ? 'اختيار موظف' : 'تغيير'),
                  ),
                ],
              ),
              const Divider(height: 10),
              _DetailRow(
                label: 'رقم الحساب',
                value: worker != null ? '${worker!.accNo}' : '—',
              ),
              _DetailRow(
                label: 'الاسم',
                value: worker?.workerName ?? 'اضغط لاختيار الموظف',
              ),
              _DetailRow(label: 'العملة', value: currency),
              _DetailRow(
                label: 'الرصيد',
                value:
                    worker != null ? worker!.balance.toStringAsFixed(2) : '—',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Text(
              '$label:',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _ConfirmRow extends StatelessWidget {
  final String label;
  final String value;

  const _ConfirmRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
