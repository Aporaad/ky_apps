import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../data/models/finance_parse.dart';
import '../../data/models/voucher_model.dart';
import '../providers/finance_providers.dart';

class WorkerWithdrawalViewScreen extends ConsumerWidget {
  final int no;
  final int year;

  const WorkerWithdrawalViewScreen({
    super.key,
    required this.no,
    required this.year,
  });

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('حذف المسحوبة'),
            content: Text('هل تريد حذف المسحوبة رقم $no/$year وقيدها نهائياً؟'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.error),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('حذف'),
              ),
            ],
          ),
    );
    if (confirmed != true || !context.mounted) {
      return;
    }
    try {
      await ref
          .read(financeRepositoryProvider)
          .deleteWorkerWithdrawal(no, year);
      ref.invalidate(workerWithdrawalsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حذف المسحوبة وقيدها')),
        );
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر الحذف: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (no: no, year: year);
    final detailAsync = ref.watch(workerWithdrawalDetailProvider(key));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('مسحوبة عاملية #$no/$year'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: () => ref.invalidate(workerWithdrawalDetailProvider(key)),
            icon: const Icon(Icons.refresh),
          ),
          if (detailAsync.value?.summary.editable == true)
            PermissionGate(
              code: Perm.workerWithdrawalsDelete,
              child: IconButton(
                tooltip: 'حذف',
                onPressed: () => _delete(context, ref),
                icon: const Icon(Icons.delete_outline, color: AppColors.error),
              ),
            ),
        ],
      ),
      body: detailAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error:
            (error, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 48,
                      color: AppColors.error,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'تعذر جلب بيانات المسحوبة\n$error',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed:
                          () => ref.invalidate(workerWithdrawalDetailProvider(key)),
                      icon: const Icon(Icons.refresh),
                      label: const Text('إعادة المحاولة'),
                    ),
                  ],
                ),
              ),
            ),
        data: (detail) => _Body(detail: detail, no: no, year: year),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  final VoucherDetail detail;
  final int no;
  final int year;

  const _Body({required this.detail, required this.no, required this.year});

  @override
  Widget build(BuildContext context) {
    final s = detail.summary;
    final dateText = s.date != null ? financeIsoDate(s.date!) : '—';
    final currency = s.curName.isNotEmpty ? s.curName : 'ريال';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: Colors.grey.shade200),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'مسحوبة رقم $no/$year',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${s.amount.toStringAsFixed(2)} $currency',
                              style: TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (detail.amountWords.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          detail.amountWords,
                          style: TextStyle(
                            color: Colors.grey.shade700,
                            fontSize: 13,
                          ),
                        ),
                      ],
                      const Divider(height: 24),
                      _InfoRow(label: 'التاريخ', value: dateText),
                      _InfoRow(
                        label: 'العامل',
                        value: '${s.accName} (${s.accNo})',
                      ),
                      _InfoRow(
                        label: 'الصندوق / العهدة',
                        value:
                            s.boxAccNo != null
                                ? '${s.boxAccNo}'
                                : '—',
                      ),
                      _InfoRow(label: 'رقم القيد', value: '${s.entryNo}'),
                      _InfoRow(
                        label: 'البيان',
                        value: s.details.isNotEmpty ? s.details : '—',
                      ),
                      if (s.createdByName != null &&
                          s.createdByName!.isNotEmpty)
                        _InfoRow(label: 'المُنشئ', value: s.createdByName!),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (detail.entryLines.isNotEmpty)
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: Colors.grey.shade200),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'سطور القيد المحاسبي (${s.entryNo})',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ...detail.entryLines.map(
                          (line) => Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.grey.shade200),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${line.accName} (${line.accNo})',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      if (line.subDetails.isNotEmpty)
                                        Text(
                                          line.subDetails,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey.shade600,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    if (line.debit > 0)
                                      Text(
                                        'مدين: ${line.debit.toStringAsFixed(2)}',
                                        style: const TextStyle(
                                          color: Colors.green,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    if (line.credit > 0)
                                      Text(
                                        'دائن: ${line.credit.toStringAsFixed(2)}',
                                        style: const TextStyle(
                                          color: AppColors.error,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TextStyle(
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
