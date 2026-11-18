import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../providers/purchases_providers.dart';
import '../widgets/purchase_invoice_card.dart';
import '../widgets/purchase_ui.dart';
import 'purchase_invoice_form_screen.dart';

/// قائمة فواتير المشتريات — بحث وفلاتر وفرز وتصفح، والحالات الأربع
/// The purchase invoice list — search, filters, sort, paging and the four states.
class PurchaseInvoicesListScreen extends ConsumerStatefulWidget {
  const PurchaseInvoicesListScreen({super.key});

  @override
  ConsumerState<PurchaseInvoicesListScreen> createState() =>
      _PurchaseInvoicesListScreenState();
}

class _PurchaseInvoicesListScreenState
    extends ConsumerState<PurchaseInvoicesListScreen> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;

    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 320) {
      ref.read(purchaseInvoicesListProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(purchaseInvoicesListProvider);
    final notifier = ref.read(purchaseInvoicesListProvider.notifier);
    final canCreate = ref.watch(
      authNotifierProvider.select((a) => a.can(Perm.purchasesCreate)),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('فواتير المشتريات'),
        actions: [
          IconButton(
            tooltip: 'فرز',
            onPressed: () => _openSort(context, notifier, state),
            icon: const Icon(Icons.swap_vert_rounded),
          ),
          IconButton(
            tooltip: 'فلترة',
            onPressed: () => _openFilters(context, notifier, state),
            icon: const Icon(Icons.filter_alt_outlined),
          ),
          if (canCreate)
            IconButton(
              tooltip: 'فاتورة جديدة',
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PurchaseInvoiceFormScreen()),
                );
                notifier.refreshNow();
              },
              icon: const Icon(Icons.add_rounded),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: TextField(
              controller: _searchController,
              onChanged: notifier.search,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'رقم الفاتورة أو المورد أو رقم فاتورة المورد',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          notifier.search('');
                          setState(() {});
                        },
                      ),
                isDense: true,
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          if (_hasActiveFilters(state))
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'عوامل فلترة مطبَّقة · ${state.total} فاتورة',
                      style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                    ),
                  ),
                  TextButton(
                    onPressed: notifier.clearFilters,
                    child: const Text('مسح', style: TextStyle(fontSize: 11.5)),
                  ),
                ],
              ),
            ),
          Expanded(child: _buildBody(state, notifier)),
        ],
      ),
    );
  }

  Widget _buildBody(
    PurchaseInvoicesListState state,
    PurchaseInvoicesListNotifier notifier,
  ) {
    if (state.isLoading && state.items.isEmpty) return PurchaseUi.loading(context);
    if (state.error != null && state.items.isEmpty) {
      return PurchaseUi.error(state.error!, notifier.load);
    }
    if (state.isEmpty) {
      return PurchaseUi.empty('لا توجد فواتير مطابقة', icon: Icons.receipt_long_outlined);
    }

    return RefreshIndicator(
      onRefresh: notifier.refreshNow,
      child: ListView.separated(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
        itemCount: state.items.length + (state.isLoadingMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          if (index >= state.items.length) {
            return const Padding(
              padding: EdgeInsets.all(14),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2.2)),
            );
          }

          return PurchaseInvoiceCard(
            invoice: state.items[index],
            onChanged: notifier.refreshNow,
          );
        },
      ),
    );
  }

  bool _hasActiveFilters(PurchaseInvoicesListState state) =>
      state.billType != null ||
      state.status != null ||
      state.hasReturns != null ||
      state.fromDate != null ||
      state.toDate != null ||
      state.minAmount != null ||
      state.maxAmount != null;

  Future<void> _openSort(
    BuildContext context,
    PurchaseInvoicesListNotifier notifier,
    PurchaseInvoicesListState state,
  ) async {
    final options = {
      'date': 'التاريخ',
      'bill_no': 'رقم الفاتورة',
      'manual_no': 'الرقم اليدوي',
      'supplier': 'المورد',
      'net': 'الصافي بعملة الحساب',
      'net_base': 'معادل الريال',
    };

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: Text('الفرز', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
            for (final entry in options.entries)
              ListTile(
                dense: true,
                title: Text(entry.value),
                trailing: state.sort == entry.key
                    ? Icon(
                        state.sortDesc ? Icons.arrow_downward : Icons.arrow_upward,
                        size: 16,
                        color: AppColors.primary,
                      )
                    : null,
                onTap: () {
                  notifier.sortBy(entry.key, desc: state.sort == entry.key ? !state.sortDesc : true);
                  Navigator.pop(sheet);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openFilters(
    BuildContext context,
    PurchaseInvoicesListNotifier notifier,
    PurchaseInvoicesListState state,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('الفلترة', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 12),
              Text('نوع السداد', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  _choice('الكل', state.billType == null, () {
                    notifier.setType(null);
                    Navigator.pop(sheet);
                  }),
                  _choice('نقدي', state.billType == 1, () {
                    notifier.setType(1);
                    Navigator.pop(sheet);
                  }),
                  _choice('آجل', state.billType == 2, () {
                    notifier.setType(2);
                    Navigator.pop(sheet);
                  }),
                ],
              ),
              const SizedBox(height: 14),
              Text('الحالة', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  _choice('الكل', state.status == null, () {
                    notifier.setStatus(null);
                    Navigator.pop(sheet);
                  }),
                  _choice('مرحّلة', state.status == 'posted', () {
                    notifier.setStatus('posted');
                    Navigator.pop(sheet);
                  }),
                  _choice('غير مرحّلة', state.status == 'unposted', () {
                    notifier.setStatus('unposted');
                    Navigator.pop(sheet);
                  }),
                ],
              ),
              const SizedBox(height: 14),
              Text('المردودات', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  _choice('الكل', state.hasReturns == null, () {
                    notifier.setHasReturns(null);
                    Navigator.pop(sheet);
                  }),
                  _choice('لها مردود', state.hasReturns == 'yes', () {
                    notifier.setHasReturns('yes');
                    Navigator.pop(sheet);
                  }),
                  _choice('بلا مردود', state.hasReturns == 'no', () {
                    notifier.setHasReturns('no');
                    Navigator.pop(sheet);
                  }),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        notifier.clearFilters();
                        Navigator.pop(sheet);
                      },
                      child: const Text('مسح الكل'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(sheet),
                      child: const Text('تم'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _choice(String label, bool selected, VoidCallback onTap) {
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 11.5)),
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }
}
