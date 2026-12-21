import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/production_models.dart';
import '../../domain/production_sections.dart';
import '../providers/production_line_providers.dart';
import '../widgets/production_widgets.dart';
import '../widgets/production_sections_shortcut.dart';
import '../widgets/section_picker_dialog.dart';
import 'approval/approval_workspace_screen.dart';
import 'cutting_delivery_screen.dart';
import 'cutting_transfer_screen.dart';
import 'cutting_receipt_screen.dart';
import 'production_pieces_sheet.dart';
import '../../../tailoring_line/presentation/screens/tailor_delivery_screen.dart';
import '../../../tailoring_line/presentation/screens/tailor_receipt_screen.dart';
import '../../../tailoring_line/presentation/screens/tailor_transfer_screen.dart';

/// شاشة محطة إنتاج — قائمة فواتير، عاملون، تحديد، وعملية واحدة
/// A production station screen — invoice list, workers, selection and one action.
class ProductionSectionScreen extends ConsumerStatefulWidget {
  final ProductionSection section;

  const ProductionSectionScreen({super.key, required this.section});

  @override
  ConsumerState<ProductionSectionScreen> createState() =>
      _ProductionSectionScreenState();
}

class _ProductionSectionScreenState extends ConsumerState<ProductionSectionScreen>
    with ProductionSectionExitMixin<ProductionSectionScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final Set<int> _selected = {};

  int? _workerNo;
  String _kind = 'active';
  DateTime _date = DateTime.now();
  bool _autoSelectedWorker = false;

  ProductionSection get section => widget.section;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // الاعتماد والتسليم والاستلام والتحويل للقص لها شاشات مخصّصة خارج القالب العام.
    // Approval, cutting delivery/receipt and cutter transfer have dedicated screens outside this shell.
    if (section.id == 'approval') return const ApprovalWorkspaceScreen();
    if (section.id == 'to_cut') return const CuttingDeliveryScreen();
    if (section.id == 'from_cut') return const CuttingReceiptScreen();
    if (section.id == 'cut_transfer') return const CuttingTransferScreen();
    if (section.id == 'to_tailor') return const TailorDeliveryScreen();
    if (section.id == 'from_tailor') return const TailorReceiptScreen();
    if (section.id == 'tailor_transfer') return const TailorTransferScreen();

    final auth = ref.watch(authNotifierProvider);

    if (!auth.can(section.viewCode)) {
      return _forbidden();
    }

    final args = _args;
    final state = ref.watch(productionListProvider(args));
    final summary = ref.watch(productionSummaryProvider);
    final mutation = ref.watch(productionMutationsProvider);
    final workersAsync = section.needsWorker
        ? ref.watch(productionWorkersProvider(section.id))
        : null;

    _maybeAutoSelectWorker(workersAsync);

    final selectedItems = state.items
        .where((invoice) => _selected.contains(invoice.ohid))
        .toList(growable: false);
    final selectedPieces = selectedItems.fold<int>(
      0,
      (sum, invoice) => sum + invoice.pieces,
    );
    final blockedTab = section.id == 'approval' && _kind == 'blocked';
    final count = summary.value?.of(section.id);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              section.title,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            Text(
              section.subtitle,
              style: TextStyle(fontSize: 10, color: AppColors.textMuted),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: _refreshAll,
            icon: const Icon(Icons.refresh_rounded, size: 20),
          ),
          ProductionSectionsShortcut(onPressed: _openSectionPicker),
          const SizedBox(width: 4),
        ],
      ),
      body: ProductionSectionsBackGuard(
        onBack: _openSectionPicker,
        canPop: canExitProduction,
        child: Column(
          children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ProductionKpiStrip(
                  items: [
                    (
                      label: 'الفواتير',
                      value: '${state.total}',
                      icon: Icons.receipt_long_outlined,
                    ),
                    (
                      label: 'القطع',
                      value: count == null ? '…' : '${count.pieces}',
                      icon: Icons.layers_outlined,
                    ),
                    if (section.needsWorker)
                      (
                        label: 'العاملون',
                        value: workersAsync?.value == null
                            ? '…'
                            : '${workersAsync!.value!.length}',
                        icon: Icons.groups_2_outlined,
                      ),
                    if (_selected.isNotEmpty)
                      (
                        label: 'المحدد',
                        value: '${_selected.length}',
                        icon: Icons.check_circle_outline,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                _searchAndTabs(state, args, blockedTab),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      '${state.total} فاتورة',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (state.isLoading && state.items.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ],
                    const Spacer(),
                    if (!blockedTab && state.items.isNotEmpty)
                      TextButton.icon(
                        onPressed: () => _selectAll(state.items),
                        icon: const Icon(Icons.select_all_rounded, size: 15),
                        label: const Text(
                          'تحديد الكل',
                          style: TextStyle(fontSize: 10.5),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _body(
              state: state,
              args: args,
              workersAsync: workersAsync,
              blockedTab: blockedTab,
            ),
          ),
          if (!blockedTab)
            PermissionGate(
              code: section.actionCode,
              child: ProductionActionBar(
                summary:
                    'المحدد: ${_selected.length} فاتورة · $selectedPieces قطعة',
                buttonLabel: section.actionLabel,
                hint: _actionHint(selectedPieces, blockedTab),
                enabled: _canAct(selectedPieces, blockedTab, auth),
                busy: mutation.isLoading,
                onPressed: () => _confirmAndRun(
                  selectedItems: selectedItems,
                  selectedPieces: selectedPieces,
                ),
              ),
            ),
        ],
        ),
      ),
    );
  }

  ProductionListArgs get _args => ProductionListArgs(
    section: section.id,
    workerNo: section.filtersByWorker ? _workerNo : null,
    kind: section.id == 'approval' ? _kind : 'active',
  );

  void _maybeAutoSelectWorker(AsyncValue<List<ProductionWorker>>? workersAsync) {
    if (!section.filtersByWorker || _workerNo != null || _autoSelectedWorker) {
      return;
    }

    final workers = workersAsync?.value;

    if (workers == null || workers.isEmpty) return;

    _autoSelectedWorker = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _workerNo == null) {
        setState(() => _workerNo = workers.first.no);
      }
    });
  }

  Widget _searchAndTabs(
    ProductionListState state,
    ProductionListArgs args,
    bool blockedTab,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _searchCtrl,
          onChanged: (value) =>
              ref.read(productionListProvider(args).notifier).search(value),
          style: TextStyle(fontSize: 12),
          decoration: InputDecoration(
            isDense: true,
            hintText: 'رقم الفاتورة، اسم العميل، الهاتف…',
            hintStyle: TextStyle(fontSize: 11),
            prefixIcon: const Icon(Icons.search_rounded, size: 18),
            suffixIcon: _searchCtrl.text.isEmpty
                ? null
                : IconButton(
                    onPressed: () {
                      _searchCtrl.clear();
                      ref
                          .read(productionListProvider(args).notifier)
                          .search('');
                    },
                    icon: const Icon(Icons.close_rounded, size: 16),
                  ),
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                color: AppColors.border.withValues(alpha: 0.7),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                color: AppColors.border.withValues(alpha: 0.7),
              ),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 10,
            ),
          ),
        ),
        if (section.id == 'approval') ...[
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'active', label: Text('قابلة للاعتماد')),
              ButtonSegment(value: 'blocked', label: Text('موقوفة / ملغية')),
            ],
            selected: {_kind},
            onSelectionChanged: (value) {
              setState(() {
                _kind = value.first;
                _selected.clear();
              });
            },
            style: ButtonStyle(
              textStyle: WidgetStateProperty.all(
                TextStyle(fontSize: 11),
              ),
            ),
          ),
        ],
        if (section.needsDate) ...[
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.event_outlined, size: 16),
              label: Text(
                'تاريخ الاستلام: ${_dateText(_date)}',
                style: TextStyle(fontSize: 11),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _body({
    required ProductionListState state,
    required ProductionListArgs args,
    required AsyncValue<List<ProductionWorker>>? workersAsync,
    required bool blockedTab,
  }) {
    final desktop = !Responsive.isMobile(context);
    final list = _buildList(state, args, blockedTab);

    if (!section.needsWorker || workersAsync == null) {
      return list;
    }

    final rail = ProductionWorkerRail(
      title: 'القصاصون',
      workers: workersAsync,
      selectedNo: _workerNo,
      onSelect: _selectWorker,
      horizontal: !desktop,
    );

    if (!desktop) {
      return Column(
        children: [
          const SizedBox(height: 4),
          rail,
          const SizedBox(height: 4),
          Expanded(child: list),
        ],
      );
    }

    return Row(
      children: [
        SizedBox(width: 270, child: rail),
        const SizedBox(width: 10),
        Expanded(child: list),
      ],
    );
  }

  Widget _buildList(
    ProductionListState state,
    ProductionListArgs args,
    bool blockedTab,
  ) {
    if (state.isLoading && state.items.isEmpty) {
      return _loadingList();
    }

    if (state.error != null && state.items.isEmpty) {
      return _errorState(state.error!);
    }

    if (state.items.isEmpty) {
      return _emptyState(blockedTab);
    }

    return RefreshIndicator(
      onRefresh: () =>
          ref.read(productionListProvider(args).notifier).refresh(),
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        itemCount: state.items.length + (state.hasMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= state.items.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Center(
                child: state.isLoadingMore
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : TextButton(
                        onPressed: () => ref
                            .read(productionListProvider(args).notifier)
                            .loadMore(),
                        child: const Text(
                          'تحميل المزيد',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
              ),
            );
          }

          final invoice = state.items[index];

          return ProductionInvoiceCard(
            invoice: invoice,
            kind: section.kind,
            selected: _selected.contains(invoice.ohid),
            selectable: !blockedTab,
            onSelected: () {
              setState(() {
                if (!_selected.add(invoice.ohid)) {
                  _selected.remove(invoice.ohid);
                }
              });
            },
            onOpen: () => _openPieces(invoice, args),
          );
        },
      ),
    );
  }

  Widget _loadingList() {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      itemCount: 5,
      itemBuilder: (context, index) => Container(
        height: 92,
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: AppColors.surfaceSubtle,
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }

  Widget _errorState(String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 40, color: AppColors.error),
            const SizedBox(height: 8),
            Text(
              error,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _refreshAll,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('إعادة المحاولة', style: TextStyle(fontSize: 11)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState(bool blockedTab) {
    final message = switch (section.id) {
      'approval' => blockedTab
          ? 'لا توجد فواتير موقوفة أو ملغية بانتظار العرض'
          : 'لا توجد طلبات بانتظار الاعتماد',
      'to_cut' => 'لا توجد قطع معتمدة بانتظار القص',
      'from_cut' => 'لا توجد قطع عند القصاصين',
      _ => 'لا توجد بيانات',
    };

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              blockedTab ? Icons.inventory_2_outlined : Icons.inbox_outlined,
              size: 44,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _refreshAll,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('تحديث', style: TextStyle(fontSize: 11)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _forbidden() {
    return Scaffold(
      appBar: AppBar(title: Text(section.title)),
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline_rounded, size: 42, color: AppColors.textMuted),
              SizedBox(height: 8),
              Text(
                'لا تملك صلاحية عرض هذا القسم',
                style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
              ),
              SizedBox(height: 4),
              Text(
                'راجع مدير النظام لمنحك صلاحية العرض',
                style: TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _canAct(
    int selectedPieces,
    bool blockedTab,
    AuthState auth,
  ) {
    if (blockedTab || _selected.isEmpty || selectedPieces > 200) return false;
    if (!auth.can(section.actionCode)) return false;

    return !section.needsWorker || _workerNo != null;
  }

  String? _actionHint(int selectedPieces, bool blockedTab) {
    if (blockedTab) return null;
    if (section.needsWorker && _workerNo == null) {
      return 'اختر القصاص من الشريط أولاً';
    }
    if (selectedPieces > 200) return 'الحد الأقصى 200 قطعة في العملية';
    if (_selected.isEmpty) return 'حدد فاتورة واحدة على الأقل';
    return null;
  }

  void _selectAll(List<ProductionInvoice> invoices) {
    var pieces = _selected.fold<int>(0, (sum, ohid) {
      final match = invoices.where((invoice) => invoice.ohid == ohid);
      return sum + (match.isEmpty ? 0 : match.first.pieces);
    });

    setState(() {
      for (final invoice in invoices) {
        if (pieces + invoice.pieces > 200) break;
        if (_selected.add(invoice.ohid)) {
          pieces += invoice.pieces;
        }
      }
    });
  }

  void _selectWorker(int no) {
    setState(() {
      _workerNo = no;
      if (section.filtersByWorker) _selected.clear();
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );

    if (picked != null && mounted) {
      setState(() => _date = picked);
    }
  }

  Future<void> _openPieces(
    ProductionInvoice invoice,
    ProductionListArgs args,
  ) async {
    final changed = await showProductionPiecesSheet(
      context,
      section: section,
      invoice: invoice,
      date: _date,
      workerNo: _workerNo,
    );

    if (changed == true && mounted) {
      _afterWrite(args);
    }
  }

  Future<void> _confirmAndRun({
    required List<ProductionInvoice> selectedItems,
    required int selectedPieces,
  }) async {
    if (_selected.isEmpty) return;

    ProductionWorker? worker;

    if (section.needsWorker) {
      final workers = ref
          .read(productionWorkersProvider(section.id))
          .value;

      if (workers != null) {
        for (final item in workers) {
          if (item.no == _workerNo) {
            worker = item;
            break;
          }
        }
      }
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(section.actionLabel),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'سيتم ${section.actionLabel} ${_selected.length} فاتورة '
              '($selectedPieces قطعة).',
              style: TextStyle(fontSize: 12.5),
            ),
            if (section.needsWorker && worker != null) ...[
              const SizedBox(height: 6),
              Text(
                'القصاص: ${worker.name}',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ],
            if (section.needsDate) ...[
              const SizedBox(height: 6),
              Text(
                'تاريخ الاستلام: ${_dateText(_date)}',
                style: TextStyle(fontSize: 12),
              ),
            ],
            if (section.id == 'approval') ...[
              const SizedBox(height: 6),
              const Text(
                'الفواتير الموقوفة أو الملغية لا تُعتمد.',
                style: TextStyle(fontSize: 10.5, color: AppColors.warning),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final repository = ref.read(productionLineRepositoryProvider);
    final mutations = ref.read(productionMutationsProvider.notifier);
    final items = [
      for (final invoice in selectedItems) {'ohid': invoice.ohid},
    ];

    final result = switch (section.kind) {
      ProductionSectionKind.approval => await mutations.run(
        () => repository.approve(items: items),
      ),
      ProductionSectionKind.delivery => await mutations.run(
        () => repository.deliver(
          cutterNo: _workerNo!,
          items: items,
        ),
      ),
      ProductionSectionKind.receipt => await mutations.run(
        () => repository.receive(
          cutterNo: _workerNo!,
          date: _isoDate(_date),
          items: items,
        ),
      ),
      ProductionSectionKind.transfer => null,
      ProductionSectionKind.planned => null,
    };

    if (!mounted) return;

    if (result == null) {
      final error = ref.read(productionMutationsProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error?.toString() ?? 'تعذر تنفيذ العملية'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    _afterWrite(_args);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.documentNo == null
              ? 'تمت العملية على ${result.pieces} قطعة'
              : 'تمت العملية — السند ${result.documentNo}',
        ),
        backgroundColor: AppColors.success,
      ),
    );
  }

  void _afterWrite(ProductionListArgs args) {
    setState(_selected.clear);
    ref.read(productionListProvider(args).notifier).refresh();
    ref.invalidate(productionSummaryProvider);
    if (section.needsWorker) {
      ref.invalidate(productionWorkersProvider(section.id));
    }
  }

  void _refreshAll() {
    ref.read(productionListProvider(_args).notifier).refresh();
    ref.invalidate(productionSummaryProvider);
    if (section.needsWorker) {
      ref.invalidate(productionWorkersProvider(section.id));
    }
  }

  Future<void> _openSectionPicker() async {
    final result = await showProductionSectionPicker(context);
    if (!mounted || result == null) return;
    if (result.exitToTailoring) {
      exitProductionSection();
      return;
    }
    final picked = result.section!;
    if (picked.id == section.id) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => picked.id == 'approval'
            ? const ApprovalWorkspaceScreen()
            : ProductionSectionScreen(section: picked),
      ),
    );
  }

}

String _isoDate(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}

String _dateText(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$day/$month/${date.year}';
}
