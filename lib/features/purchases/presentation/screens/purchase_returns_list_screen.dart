import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../providers/purchases_providers.dart';
import '../widgets/purchase_return_card.dart';
import '../widgets/purchase_ui.dart';
import 'purchase_return_form_screen.dart';

/// قائمة مردودات المشتريات
/// The purchase return list.
class PurchaseReturnsListScreen extends ConsumerStatefulWidget {
  const PurchaseReturnsListScreen({super.key});

  @override
  ConsumerState<PurchaseReturnsListScreen> createState() =>
      _PurchaseReturnsListScreenState();
}

class _PurchaseReturnsListScreenState
    extends ConsumerState<PurchaseReturnsListScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (!_scroll.hasClients) return;
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 300) {
        ref.read(purchaseReturnsListProvider.notifier).loadMore();
      }
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(purchaseReturnsListProvider);
    final notifier = ref.read(purchaseReturnsListProvider.notifier);
    final auth = ref.watch(authNotifierProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('مردودات المشتريات'),
        actions: [
          IconButton(
            tooltip: 'فرز',
            icon: const Icon(Icons.swap_vert_rounded),
            onPressed: () => _sort(notifier, state),
          ),
          if (auth.can(Perm.purchasesReturnsCreate))
            IconButton(
              tooltip: 'مردود جديد',
              icon: const Icon(Icons.add_rounded),
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PurchaseReturnFormScreen()),
                );
                notifier.refreshNow();
              },
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: TextField(
              controller: _search,
              onChanged: notifier.search,
              decoration: InputDecoration(
                hintText: 'رقم المردود أو الفاتورة أو المورد',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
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
          Expanded(child: _body(state, notifier)),
        ],
      ),
    );
  }

  Widget _body(PurchaseReturnsListState state, PurchaseReturnsListNotifier notifier) {
    if (state.isLoading && state.items.isEmpty) return PurchaseUi.loading(context);
    if (state.error != null && state.items.isEmpty) {
      return PurchaseUi.error(state.error!, notifier.load);
    }
    if (state.isEmpty) {
      return PurchaseUi.empty('لا توجد مردودات مطابقة', icon: Icons.assignment_return_outlined);
    }

    return RefreshIndicator(
      onRefresh: notifier.refreshNow,
      child: ListView.separated(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
        itemCount: state.items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) => PurchaseReturnCard(item: state.items[index]),
      ),
    );
  }

  Future<void> _sort(
    PurchaseReturnsListNotifier notifier,
    PurchaseReturnsListState state,
  ) async {
    final options = {
      'date': 'التاريخ',
      'return_no': 'رقم المردود',
      'bill_no': 'رقم الفاتورة',
      'supplier': 'المورد',
      'net': 'الصافي',
    };

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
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
                  notifier.sortBy(entry.key);
                  Navigator.pop(sheet);
                },
              ),
          ],
        ),
      ),
    );
  }
}
