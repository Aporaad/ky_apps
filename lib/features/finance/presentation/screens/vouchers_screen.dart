import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/finance_list_query.dart';
import '../../data/models/voucher_model.dart';
import '../providers/finance_providers.dart';
import '../widgets/finance_list_panel.dart';
import '../widgets/voucher_card.dart';

typedef VoucherListOutput =
    void Function(
      VoucherListKey key,
      FinanceListQuery query,
      FinanceOutput output,
    );

class VouchersScreen extends ConsumerWidget {
  final VoucherDirection direction;
  final ValueChanged<VoucherKey> onOpen;
  final ValueChanged<VoucherKey> onEdit;
  final VoidCallback onCreate;
  final VoucherListOutput onOutput;
  const VouchersScreen({
    super.key,
    required this.direction,
    required this.onOpen,
    required this.onEdit,
    required this.onCreate,
    required this.onOutput,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allowed = ref.watch(
      authNotifierProvider.select((auth) => auth.can(direction.viewCode)),
    );
    return DefaultTabController(
      length: VoucherKind.values.length,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Text(direction.pluralLabel),
          bottom:
              allowed
                  ? TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    tabs: [
                      for (final kind in VoucherKind.values)
                        Tab(text: kind.label),
                    ],
                  )
                  : null,
        ),
        body:
            !allowed
                ? const Center(child: Text('لا توجد صلاحية لعرض السندات'))
                : TabBarView(
                  children: [
                    for (final kind in VoucherKind.values)
                      _VoucherListBody(
                        listKey: (direction: direction, kind: kind),
                        onOpen: onOpen,
                        onEdit: onEdit,
                        onCreate: onCreate,
                        onOutput:
                            (query, output) => onOutput(
                              (direction: direction, kind: kind),
                              query,
                              output,
                            ),
                      ),
                  ],
                ),
      ),
    );
  }
}

class _VoucherListBody extends ConsumerWidget {
  final VoucherListKey listKey;
  final ValueChanged<VoucherKey> onOpen;
  final ValueChanged<VoucherKey> onEdit;
  final VoidCallback onCreate;
  final FinanceListOutput onOutput;
  const _VoucherListBody({
    required this.listKey,
    required this.onOpen,
    required this.onEdit,
    required this.onCreate,
    required this.onOutput,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = vouchersProvider(listKey);
    final state = ref.watch(provider);
    final busy = ref.watch(financeMutationsProvider).isLoading;
    return FinanceListPanel<VoucherSummary>(
      state: state,
      notifier: ref.read(provider.notifier),
      direction: listKey.direction,
      module: listKey.direction.module,
      onOutput: onOutput,
      createActions: [
        PermissionGate(
          code: '${listKey.direction.module}.create',
          child: FilledButton.icon(
            onPressed: onCreate,
            icon: const Icon(Icons.add),
            label: Text('${listKey.direction.label} جديد'),
          ),
        ),
      ],
      cardBuilder:
          (voucher) => VoucherCard(
            voucher: voucher,
            busy: busy,
            onTap: () => onOpen(voucher.key),
            onEdit: () => onEdit(voucher.key),
            onDelete: () async {
              final deleted = await ref
                  .read(financeMutationsProvider.notifier)
                  .deleteVoucher(voucher.key);
              if (!context.mounted) return;
              final error = ref.read(financeMutationsProvider).error;
              if (deleted == true || error != null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(error?.toString() ?? 'تم حذف السند')),
                );
              }
            },
          ),
    );
  }
}
