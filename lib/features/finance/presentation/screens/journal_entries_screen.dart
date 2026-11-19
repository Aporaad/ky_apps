import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/finance_form_models.dart';
import '../../data/models/journal_entry_model.dart';
import '../providers/finance_providers.dart';
import '../widgets/entry_card.dart';
import '../widgets/finance_list_actions.dart';
import '../widgets/finance_list_panel.dart';

/// Navigation callbacks are shared by the portal and home shortcuts.
///
/// ── الفلترة والترتيب والتحديث أيقونات في الشريط العلوي، لا أزرار داخل القائمة؛ لذلك تحتاج
///    الشاشة معرفة التبويب النشط وتبني أيقوناته من مزوّد ذلك التبويب مباشرة.
/// ── Filter, sort and refresh are app-bar icons rather than buttons inside the list, so this
///    screen owns the active tab and builds the icons from that tab's own notifier.
class JournalEntriesScreen extends ConsumerStatefulWidget {
  final ValueChanged<EntryKey> onOpen;
  final ValueChanged<EntryKey> onEdit;
  final ValueChanged<VoucherKey> onOpenVoucher;
  final ValueChanged<EntryFormMode> onCreate;
  final EntryStatus initialStatus;
  const JournalEntriesScreen({
    super.key,
    required this.onOpen,
    required this.onEdit,
    required this.onOpenVoucher,
    required this.onCreate,
    this.initialStatus = EntryStatus.posted,
  });

  @override
  ConsumerState<JournalEntriesScreen> createState() =>
      _JournalEntriesScreenState();
}

class _JournalEntriesScreenState extends ConsumerState<JournalEntriesScreen>
    with SingleTickerProviderStateMixin {
  TabController? _tabs;

  @override
  void dispose() {
    _tabs?.removeListener(_onTabChanged);
    _tabs?.dispose();
    super.dispose();
  }

  /// التبويبات تتبع صلاحيات المستخدم، فقد يتغير عددها دون إعادة إنشاء الشاشة
  /// The tabs follow the user's grants and their count can change without a fresh screen.
  TabController _tabsFor(int length, int initialIndex) {
    final current = _tabs;
    if (current != null && current.length == length) return current;
    current?.dispose();
    final created = TabController(
      length: length,
      initialIndex: initialIndex,
      vsync: this,
    )..addListener(_onTabChanged);
    return _tabs = created;
  }

  // أيقونات الشريط العلوي تتبع التبويب النشط: إعادة بناء عند استقراره لا مع كل إطار حركة
  // The app-bar icons follow the active tab: rebuild when it settles, not every animation frame.
  void _onTabChanged() {
    final tabs = _tabs;
    if (tabs != null && !tabs.indexIsChanging) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authNotifierProvider);
    final statuses =
        EntryStatus.values.where((status) => auth.can(status.viewCode)).toList();
    if (statuses.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('القيود العامة')),
        body: const Center(child: Text('لا توجد صلاحية لعرض القيود')),
      );
    }

    final wanted = statuses.indexOf(widget.initialStatus);
    final tabs = _tabsFor(statuses.length, wanted < 0 ? 0 : wanted);
    final active = statuses[tabs.index];
    final provider = journalEntriesProvider(active);
    final state = ref.watch(provider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('القيود العامة'),
        actions: [
          FinanceListActions(
            state: state,
            notifier: ref.read(provider.notifier),
            status: active,
          ),
        ],
        bottom: TabBar(
          controller: tabs,
          tabs: [for (final status in statuses) Tab(text: status.label)],
        ),
      ),
      body: TabBarView(
        controller: tabs,
        children: [
          for (final status in statuses)
            EntryListBody(
              key: ValueKey(status),
              status: status,
              onOpen: widget.onOpen,
              onEdit: widget.onEdit,
              onOpenVoucher: widget.onOpenVoucher,
              onCreate: widget.onCreate,
            ),
        ],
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
  const EntryListBody({
    super.key,
    required this.status,
    required this.onOpen,
    required this.onEdit,
    required this.onOpenVoucher,
    required this.onCreate,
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
