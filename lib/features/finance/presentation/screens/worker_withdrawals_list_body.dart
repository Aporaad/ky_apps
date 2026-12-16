import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/voucher_model.dart';
import '../providers/finance_providers.dart';
import '../widgets/finance_list_actions.dart';
import '../widgets/finance_list_panel.dart';
import '../widgets/voucher_card.dart';

/// شاشة قائمة مسحوبات العاملين المستقلة بالكامل عن سندات الصرف
class WorkerWithdrawalsScreen extends ConsumerWidget {
  final ValueChanged<VoucherKey> onOpen;
  final ValueChanged<VoucherKey> onEdit;
  final VoidCallback onCreate;

  const WorkerWithdrawalsScreen({
    super.key,
    required this.onOpen,
    required this.onEdit,
    required this.onCreate,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allowed = ref.watch(
      authNotifierProvider.select((auth) => auth.can(Perm.workerWithdrawalsView)),
    );
    final provider = workerWithdrawalsProvider;
    final state = ref.watch(provider);
    final busy = ref.watch(financeMutationsProvider).isLoading;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('مسحوبات العاملين'),
        actions: [
          if (allowed)
            FinanceListActions(
              state: state,
              notifier: ref.read(provider.notifier),
              direction: VoucherDirection.payment,
            ),
        ],
      ),
      body: !allowed
          ? const Center(child: Text('لا توجد صلاحية لعرض مسحوبات العاملين'))
          : FinanceListPanel<VoucherSummary>(
              state: state,
              notifier: ref.read(provider.notifier),
              direction: VoucherDirection.payment,
              createActions: [
                PermissionGate(
                  code: Perm.workerWithdrawalsCreate,
                  child: FilledButton.icon(
                    onPressed: onCreate,
                    icon: const Icon(Icons.add),
                    label: const Text('مسحوبة عاملية جديدة'),
                  ),
                ),
              ],
              cardBuilder: (voucher) => VoucherCard(
                voucher: voucher,
                busy: busy,
                updateCode: Perm.workerWithdrawalsUpdate,
                deleteCode: Perm.workerWithdrawalsDelete,
                onTap: () => onOpen(voucher.key),
                onEdit: () => onEdit(voucher.key),
                onDelete: () async {
                  try {
                    await ref
                        .read(financeRepositoryProvider)
                        .deleteWorkerWithdrawal(voucher.key.no, voucher.key.year);
                    if (context.mounted) {
                      ref.invalidate(provider);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم حذف المسحوبة وقيدها')),
                      );
                    }
                  } catch (error) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('تعذر الحذف: $error')),
                      );
                    }
                  }
                },
              ),
            ),
    );
  }
}
