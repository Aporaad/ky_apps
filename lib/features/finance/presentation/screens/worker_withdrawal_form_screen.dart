import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/arabic_number_words.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/worker_account_model.dart';
import '../../data/models/finance_document_key.dart';
import '../../data/repositories/finance_repository.dart';
import '../providers/finance_providers.dart';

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
  ConsumerState<WorkerWithdrawalFormScreen> createState() => _WorkerWithdrawalFormScreenState();
}

class _WorkerWithdrawalFormScreenState extends ConsumerState<WorkerWithdrawalFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _details = TextEditingController();
  WorkerAccount? _worker;
  int? _boxAccNo;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    _details.dispose();
    super.dispose();
  }

  double get _amountValue => double.tryParse(_amount.text.trim().replaceAll(',', '.')) ?? 0;

  void _markDirty() => widget.onDirtyChanged?.call(
    _amount.text.trim().isNotEmpty || _details.text.trim().isNotEmpty || _worker != null,
  );

  Future<void> _save() async {
    if (_saving || (widget.sharedSaving?.value ?? false)) return;
    if (!(_formKey.currentState?.validate() ?? false) || _worker == null || _boxAccNo == null) return;
    setState(() => _saving = true);
    widget.sharedSaving?.value = true;
    final token = CancelToken();
    try {
      final key = await ref.read(financeRepositoryProvider).saveWorkerWithdrawal(
        boxAccNo: _boxAccNo!,
        workerAccNo: _worker!.accNo,
        amount: _amountValue,
        details: _details.text,
        existing: widget.existing,
        cancelToken: token,
      );
      if (mounted) {
        widget.onDirtyChanged?.call(false);
        if (widget.onFinished != null) {
          widget.onFinished!();
        } else {
          Navigator.pop(context, true);
        }
      }
      debugPrint('worker withdrawal saved: ${key.no}/${key.year}');
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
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
    final canChooseBox = ref.watch(authNotifierProvider.select((a) => a.can('tailoring.cash_boxes_view')));
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('مسحوبة عاملية جديدة')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: workers.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => Center(child: Text('تعذر جلب حسابات العاملين\n$error', textAlign: TextAlign.center)),
            data: (items) => reference.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(child: Text('تعذر جلب الصناديق\n$error', textAlign: TextAlign.center)),
              data: (refData) {
                final boxes = refData.boxes.where((b) => b.boxKind == 'cash').toList();
                _boxAccNo ??= refData.defaultCash;
                return Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.all(24),
                    shrinkWrap: true,
                    children: [
                      DropdownButtonFormField<WorkerAccount>(
                        value: _worker,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'حساب العامل', prefixIcon: Icon(Icons.person)),
                        items: [
                          for (final item in items)
                            DropdownMenuItem(
                              value: item,
                              child: Text(
                                '${item.workerName} — ${item.accName} (${item.balance.toStringAsFixed(2)})',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                softWrap: true,
                              ),
                            ),
                        ],
                        onChanged: (value) {
                          setState(() => _worker = value);
                          _markDirty();
                        },
                        validator: (value) => value == null ? 'اختر حساب العامل' : null,
                      ),
                      const SizedBox(height: 16),
                      if (canChooseBox)
                        DropdownButtonFormField<int>(
                          value: _boxAccNo,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'الصندوق', prefixIcon: Icon(Icons.account_balance_wallet)),
                          items: [for (final box in boxes) DropdownMenuItem(value: box.accNo, child: Text('${box.accName} (${box.accNo})'))],
                          onChanged: (value) => setState(() => _boxAccNo = value),
                        )
                      else
                        InputDecorator(
                          decoration: const InputDecoration(labelText: 'الصندوق', prefixIcon: Icon(Icons.account_balance_wallet)),
                          child: Text(
                            boxes.where((b) => b.accNo == _boxAccNo).isEmpty
                                ? 'الصندوق الافتراضي'
                                : boxes.firstWhere((b) => b.accNo == _boxAccNo).accName,
                          ),
                        ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _amount,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(labelText: 'المبلغ', prefixIcon: Icon(Icons.payments)),
                        onChanged: (_) {
                          setState(() {});
                          _markDirty();
                        },
                        validator: (value) => _amountValue <= 0 ? 'أدخل مبلغاً صحيحاً' : null,
                      ),
                      const SizedBox(height: 8),
                      Text('تفقيط: ${_amountValue > 0 ? ArabicNumberWords.amount(_amountValue) : '—'}', style: Theme.of(context).textTheme.bodyMedium),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _details,
                        minLines: 2,
                        maxLines: 4,
                        maxLength: 150,
                        textInputAction: TextInputAction.done,
                        decoration: const InputDecoration(labelText: 'البيان', prefixIcon: Icon(Icons.notes)),
                        validator: (value) => value == null || value.trim().isEmpty ? 'أدخل البيان' : null,
                        onChanged: (_) => _markDirty(),
                        onFieldSubmitted: (_) => _save(),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save),
                        label: Text(_saving ? 'جارٍ الحفظ...' : 'حفظ المسحوبة'),
                      ),
                      const SizedBox(height: 8),
                      const Text('العملة والتاريخ يحددهما الخادم تلقائياً.', textAlign: TextAlign.center),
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
