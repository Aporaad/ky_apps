import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../providers/suppliers_providers.dart';
import '../widgets/purchase_ui.dart';
import '../widgets/supplier_card.dart';
import 'supplier_form_screen.dart';

/// قائمة الموردين — الاسم والرصيد وآخر شراء
/// The supplier list — name, balance and last purchase.
class SuppliersListScreen extends ConsumerStatefulWidget {
  const SuppliersListScreen({super.key});

  @override
  ConsumerState<SuppliersListScreen> createState() => _SuppliersListScreenState();
}

class _SuppliersListScreenState extends ConsumerState<SuppliersListScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (!_scroll.hasClients) return;
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 300) {
        ref.read(suppliersListProvider.notifier).loadMore();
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
    final state = ref.watch(suppliersListProvider);
    final notifier = ref.read(suppliersListProvider.notifier);
    final auth = ref.watch(authNotifierProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('الموردون'),
        actions: [
          if (auth.can(Perm.purchasesSuppliersCreate))
            IconButton(
              tooltip: 'مورد جديد',
              icon: const Icon(Icons.person_add_alt_1_rounded),
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SupplierFormScreen()),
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
                hintText: 'اسم المورد أو رقمه أو هاتفه',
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

  Widget _body(SuppliersListState state, SuppliersListNotifier notifier) {
    if (state.isLoading && state.items.isEmpty) return PurchaseUi.loading(context);
    if (state.error != null && state.items.isEmpty) {
      return PurchaseUi.error(state.error!, notifier.load);
    }
    if (state.isEmpty) {
      return PurchaseUi.empty('لا يوجد موردون مطابقون', icon: Icons.local_shipping_outlined);
    }

    return RefreshIndicator(
      onRefresh: notifier.refreshNow,
      child: ListView.separated(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
        itemCount: state.items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) => SupplierCard(item: state.items[index]),
      ),
    );
  }
}
