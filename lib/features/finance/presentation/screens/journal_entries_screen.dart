import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/finance_form_models.dart';
import '../../data/models/finance_list_query.dart';
import '../../data/models/journal_entry_model.dart';
import '../providers/finance_providers.dart';
import '../widgets/entry_card.dart';
import '../widgets/finance_list_panel.dart';

typedef EntryListOutput =
    void Function(
      EntryStatus status,
      FinanceListQuery query,
      FinanceOutput output,
    );

/// Navigation callbacks are shared by the portal and home shortcuts.
class JournalEntriesScreen extends ConsumerWidget {
  final ValueChanged<EntryKey> onOpen;
  final ValueChanged<EntryKey> onEdit;
  final ValueChanged<VoucherKey> onOpenVoucher;
  final ValueChanged<EntryFormMode> onCreate;
  final EntryListOutput onOutput;
  final EntryStatus initialStatus;
  const JournalEntriesScreen({
    super.key,
    required this.onOpen,
    required this.onEdit,
    required this.onOpenVoucher,
    required this.onCreate,
    required this.onOutput,
    this.initialStatus = EntryStatus.posted,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authNotifierProvider);
    final statuses =
        EntryStatus.values
            .where((status) => auth.can(status.viewCode))
            .toList();
    if (statuses.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('القيود العامة')),
        body: const Center(child: Text('لا توجد صلاحية لعرض القيود')),
      );
    }
    return DefaultTabController(
      key: ValueKey(statuses.map((status) => status.name).join(',')),
      length: statuses.length,
      initialIndex:
          statuses.contains(initialStatus)
              ? statuses.indexOf(initialStatus)
              : 0,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('القيود العامة'),
          bottom: TabBar(
            tabs: [for (final status in statuses) Tab(text: status.label)],
          ),
        ),
        body: TabBarView(
          children: [
            for (final status in statuses)
              EntryListBody(
                key: ValueKey(status),
                status: status,
                onOpen: onOpen,
                onEdit: onEdit,
                onOpenVoucher: onOpenVoucher,
                onCreate: onCreate,
                onOutput: (query, output) => onOutput(status, query, output),
              ),
          ],
        ),
      ),
    );
  }
}

/// The temporary-entry screen and the temporary tab use this exact body.
class EntryListBody extends ConsumerWidget {
  final EntryStatus status;
  final ValueChanged<EntryKey> onOpen;
  final ValueChanged<EntryKey> onEdit;
  final ValueChanged<VoucherKey> onOpenVoucher;
  final ValueChanged<EntryFormMode> onCreate;
  final FinanceListOutput onOutput;
  const EntryListBody({
    super.key,
    required this.status,
    required this.onOpen,
    required this.onEdit,
    required this.onOpenVoucher,
    required this.onCreate,
    required this.onOutput,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(
      authNotifierProvider.select((auth) => auth.can(status.viewCode)),
    )) {
      return const Center(child: Text('لا توجد صلاحية لعرض القيود'));
    }
    final provider = journalEntriesProvider(status);
    final state = ref.watch(provider);
    final busy = ref.watch(financeMutationsProvider).isLoading;
    return FinanceListPanel<JournalEntrySummary>(
      state: state,
      notifier: ref.read(provider.notifier),
      status: status,
      module: status.module,
      onOutput: onOutput,
      createActions: [
        PermissionGate(
          code: '${status.module}.create',
          child: FilledButton.icon(
            onPressed:
                () => onCreate(
                  status == EntryStatus.temp
                      ? EntryFormMode.temp
                      : EntryFormMode.posted,
                ),
            icon: const Icon(Icons.add),
            label: const Text('قيد جديد'),
          ),
        ),
        if (status == EntryStatus.posted)
          PermissionGate(
            code: Perm.journalClosingCreate,
            child: OutlinedButton.icon(
              onPressed: () => onCreate(EntryFormMode.closing),
              icon: const Icon(Icons.event_available),
              label: const Text('قيد إقفال'),
            ),
          ),
      ],
      cardBuilder:
          (entry) => EntryCard(
            entry: entry,
            busy: busy,
            onTap: () => onOpen(entry.key),
            onEdit: () => onEdit(entry.key),
            onOpenVoucher:
                entry.voucher == null
                    ? null
                    : () => onOpenVoucher(entry.voucher!.key),
            onPost:
                () => _mutate(
                  context,
                  ref,
                  () => ref
                      .read(financeMutationsProvider.notifier)
                      .postEntry(entry.entryNo),
                  'تم ترحيل القيد',
                ),
            onDelete:
                () => _mutate(
                  context,
                  ref,
                  () => ref
                      .read(financeMutationsProvider.notifier)
                      .deleteEntry(entry.key),
                  'تم حذف القيد',
                ),
          ),
    );
  }

  Future<void> _mutate(
    BuildContext context,
    WidgetRef ref,
    Future<Object?> Function() action,
    String message,
  ) async {
    final result = await action();
    if (!context.mounted) return;
    final error = ref.read(financeMutationsProvider).error;
    if (result != null || error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error?.toString() ?? message)));
    }
  }
}
