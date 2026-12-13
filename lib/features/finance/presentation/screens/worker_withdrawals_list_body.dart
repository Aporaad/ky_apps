import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/permission_gate.dart';
import '../../data/models/voucher_model.dart';
import '../providers/finance_providers.dart';
import '../widgets/finance_list_panel.dart';
import '../widgets/voucher_card.dart';

class WorkerWithdrawalsListBody extends ConsumerWidget {
  final ValueChanged<VoucherKey> onOpen;
  final ValueChanged<VoucherKey> onEdit;
  final VoidCallback onCreate;
  const WorkerWithdrawalsListBody({
    super.key,
    required this.onOpen,
    required this.onEdit,
    required this.onCreate,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = workerWithdrawalsProvider;
    final state = ref.watch(provider);
    final busy = ref.watch(financeMutationsProvider).isLoading;
    return FinanceListPanel<VoucherSummary>(
      state: state,
      notifier: ref.read(provider.notifier),
      direction: VoucherDirection.payment,
      createActions: [
        PermissionGate(
          code: 'payments.create',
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
        onTap: () => onOpen(voucher.key),
        onEdit: () => onEdit(voucher.key),
        onDelete: () async {
          await ref.read(financeMutationsProvider.notifier).deleteVoucher(voucher.key);
          if (context.mounted) ref.invalidate(provider);
        },
      ),
    );
  }
}
