import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/voucher_model.dart';
import '../providers/finance_providers.dart';
import '../widgets/finance_list_actions.dart';
import '../widgets/finance_list_panel.dart';
import '../widgets/voucher_card.dart';
import 'worker_withdrawals_list_body.dart';

class VouchersScreen extends ConsumerStatefulWidget {
  final VoucherDirection direction;
  final ValueChanged<VoucherKey> onOpen;
  final ValueChanged<VoucherKey> onEdit;
  final VoidCallback onCreate;
  final bool workerOnly;
  const VouchersScreen({
    super.key,
    required this.direction,
    required this.onOpen,
    required this.onEdit,
    required this.onCreate,
    this.workerOnly = false,
  });

  @override
  ConsumerState<VouchersScreen> createState() => _VouchersScreenState();
}

class _VouchersScreenState extends ConsumerState<VouchersScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: VoucherKind.values.length,
    vsync: this,
  )..addListener(_onTabChanged);

  @override
  void dispose() {
    _tabs.removeListener(_onTabChanged);
    _tabs.dispose();
    super.dispose();
  }

  // أيقونات الشريط العلوي تتبع التبويب النشط: إعادة بناء عند استقراره لا مع كل إطار حركة
  // The app-bar icons follow the active tab: rebuild when it settles, not every animation frame.
  void _onTabChanged() {
    if (!_tabs.indexIsChanging) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final allowed = ref.watch(
      authNotifierProvider.select((auth) => auth.can(widget.direction.viewCode)),
    );
    // كل تبويب قائمة مستقلة بحالتها: الأيقونات تُبنى من مزوّد التبويب المعروض الآن
    // Every tab is a list with its own state, so the icons come from the visible tab's notifier.
    final listKey = (direction: widget.direction, kind: VoucherKind.values[_tabs.index]);
    final provider = vouchersProvider(listKey);
    final state = ref.watch(provider);
    final workerState = ref.watch(workerWithdrawalsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(widget.direction.pluralLabel),
        actions: [
          if (allowed && widget.workerOnly)
            FinanceListActions(
              state: workerState,
              notifier: ref.read(workerWithdrawalsProvider.notifier),
              direction: widget.direction,
            ),
          if (allowed && !widget.workerOnly)
            FinanceListActions(
              state: state,
              notifier: ref.read(provider.notifier),
              direction: widget.direction,
            ),
        ],
        bottom:
            allowed && !widget.workerOnly
                ? TabBar(
                  controller: _tabs,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    for (final kind in VoucherKind.values) Tab(text: kind.label),
                  ],
                )
                : null,
      ),
      body:
          !allowed
              ? const Center(child: Text('لا توجد صلاحية لعرض السندات'))
              : widget.workerOnly
              ? WorkerWithdrawalsListBody(
                  onOpen: widget.onOpen,
                  onEdit: widget.onEdit,
                  onCreate: widget.onCreate,
                )
              : TabBarView(
                controller: _tabs,
                children: [
                  for (final kind in VoucherKind.values)
                    _VoucherListBody(
                      listKey: (direction: widget.direction, kind: kind),
                      onOpen: widget.onOpen,
                      onEdit: widget.onEdit,
                      onCreate: widget.onCreate,
                    ),
                ],
              ),
    );
  }
}

class _VoucherListBody extends ConsumerWidget {
  final VoucherListKey listKey;
  final ValueChanged<VoucherKey> onOpen;
  final ValueChanged<VoucherKey> onEdit;
  final VoidCallback onCreate;
  const _VoucherListBody({
    required this.listKey,
    required this.onOpen,
    required this.onEdit,
    required this.onCreate,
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
