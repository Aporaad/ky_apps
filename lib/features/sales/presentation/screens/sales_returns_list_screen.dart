import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/sales_filter_options_model.dart';
import '../../data/models/sales_return_model.dart';
import '../../data/repositories/sales_repository.dart';
import '../providers/sales_providers.dart';
import '../widgets/sales_return_card.dart';
import '../widgets/sales_return_filter_sheet.dart';
import '../widgets/sales_sort_sheet.dart';
import 'sales_return_form_screen.dart';
import 'sales_return_view_screen.dart';

/// قائمة مردودات المبيعات — بحث وفلترة وفرز وتصفح، والنقر يفتح الاستعراض.
/// The sales-returns list — search, filters, sort, paging; tapping opens the view.
class SalesReturnsListScreen extends ConsumerStatefulWidget {
  const SalesReturnsListScreen({super.key});

  @override
  ConsumerState<SalesReturnsListScreen> createState() =>
      _SalesReturnsListScreenState();
}

class _SalesReturnsListScreenState extends ConsumerState<SalesReturnsListScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  static const List<SalesSortOption> _sortOptions = [
    (key: 'date', label: 'التاريخ'),
    (key: 'return_no', label: 'رقم المردود'),
    (key: 'manual_no', label: 'الرقم اليدوي'),
    (key: 'customer', label: 'اسم العميل'),
    (key: 'total', label: 'الإجمالي'),
    (key: 'net', label: 'الصافي'),
  ];

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final notifier = ref.read(salesReturnsListProvider.notifier);
      notifier.resetTransient();
      _searchCtrl.clear();
      notifier.load();
    });
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final remaining = _scrollCtrl.position.maxScrollExtent - _scrollCtrl.position.pixels;
    if (remaining < 320) ref.read(salesReturnsListProvider.notifier).loadMore();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(salesReturnsListProvider);
    final auth = ref.watch(authNotifierProvider.select((a) => (
          create: a.can(Perm.salesReturnsCreate),
          update: a.can(Perm.salesReturnsUpdate),
          delete: a.can(Perm.salesReturnsDelete),
        )));
    final canCreate = auth.create;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'مردودات المبيعات',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        actions: [
          if (canCreate)
            IconButton(
              onPressed: _openCreate,
              icon: const Icon(Icons.add_rounded),
              tooltip: 'إضافة مردود',
            ),
          IconButton(
            onPressed: () => ref.read(salesReturnsListProvider.notifier).refresh(),
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'تحديث',
          ),
        ],
      ),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              onPressed: _onAdd,
              icon: const Icon(Icons.add_rounded),
              label: const Text('مردود جديد'),
            )
          : null,
      body: Column(
        children: [
          _buildSearchBar(state),
          Expanded(child: _buildContent(state, auth)),
        ],
      ),
    );
  }

  /// إجراءات الكتابة على البطاقة: تعديل/حذف — كلٌّ خلف صلاحيته، ولا تُعرض بلا منح.
  /// The card's write actions: edit / delete — each behind its grant, never shown without one.
  List<Widget> _cardActions(
    SalesReturnSummary returnItem,
    ({bool create, bool update, bool delete}) auth,
  ) {
    final actions = <Widget>[];

    if (auth.update) {
      actions.add(_action(
        icon: Icons.edit_outlined,
        tooltip: 'تعديل',
        color: AppColors.primary,
        onTap: () => _openEdit(returnItem),
      ));
    }

    if (auth.delete) {
      actions.add(_action(
        icon: Icons.delete_outline_rounded,
        tooltip: 'حذف',
        color: AppColors.error,
        onTap: () => _confirmDelete(returnItem),
      ));
    }

    return actions;
  }

  Widget _action({
    required IconData icon,
    required String tooltip,
    required Color color,
    required VoidCallback onTap,
  }) {
    return IconButton(
      onPressed: onTap,
      icon: Icon(icon, size: 19),
      color: color,
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
    );
  }

  /// إنشاء مردود جديد / create a new return.
  Future<void> _openCreate() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const SalesReturnFormScreen()),
    );
  }

  /// تعديل: يُحمَّل المردود كاملاً ثم يُفتح النموذج معبّأً.
  /// Edit: the full return is loaded, then the form opens prefilled.
  Future<void> _openEdit(SalesReturnSummary returnItem) async {
    try {
      final detail = await ref
          .read(salesRepositoryProvider)
          .fetchReturn(returnItem.returnNo, returnItem.year);

      if (!mounted) return;

      await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => SalesReturnFormScreen(initial: detail),
        ),
      );
    } on SalesException catch (e) {
      _snack(e.displayMessage);
    }
  }

  /// حذف فيزيائي: حوار تأكيد يذكر الهوية والمبلغ قبل أي طلب.
  /// Physical delete: a confirmation naming the identity and amount before any request.
  Future<void> _confirmDelete(SalesReturnSummary returnItem) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تأكيد حذف المردود', style: TextStyle(fontSize: 15)),
        content: Text(
          'سيُحذف المستند ${returnItem.referenceLabel} نهائياً مع سطوره وقيده '
          'المحاسبي وأثر المخزون. لا يمكن التراجع عن الحذف.',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await ref
          .read(salesRepositoryProvider)
          .deleteReturn(returnItem.returnNo, returnItem.year);

      if (!mounted) return;
      _snack('تم حذف المردود ${returnItem.referenceLabel}');
      await ref.read(salesReturnsListProvider.notifier).refresh();
    } on SalesException catch (e) {
      _snack(e.firstFieldError ?? e.displayMessage);
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  /// إجراء الإضافة: يفتح نموذج الإنشاء مباشرة.
  /// The add action: opens the create form directly.
  void _onAdd() => _openCreate();

  Widget _buildSearchBar(SalesReturnsListState state) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Column(
        children: [
          TextField(
            controller: _searchCtrl,
            onChanged: (q) => ref.read(salesReturnsListProvider.notifier).search(q),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              hintText: 'رقم المردود / رقم الفاتورة الأصلية / اسم العميل',
              hintStyle: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: _searchCtrl.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        ref.read(salesReturnsListProvider.notifier).search('');
                      },
                    ),
              filled: true,
              fillColor: AppColors.surfaceSubtle,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: _openFilterSheet,
                icon: const Icon(Icons.filter_alt_rounded, size: 16),
                label: Text(
                  state.hasActiveFilters
                      ? 'فلترة (${state.activeFilterCount})'
                      : 'فلترة',
                  style: const TextStyle(fontSize: 11.5),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: state.hasActiveFilters
                      ? AppColors.primary
                      : AppColors.textSecondary,
                  side: BorderSide(
                    color: state.hasActiveFilters
                        ? AppColors.primary
                        : AppColors.border,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  visualDensity: VisualDensity.compact,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _openSortSheet,
                  icon: Icon(
                    state.sortDesc
                        ? Icons.arrow_downward_rounded
                        : Icons.arrow_upward_rounded,
                    size: 14,
                  ),
                  label: Text(
                    'ترتيب: ${state.sortField.label}',
                    style: const TextStyle(fontSize: 11.5),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                    side: const BorderSide(color: AppColors.border),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
              if (!state.isLoading && state.error == null) ...[
                const SizedBox(width: 8),
                Text('${state.total}',
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textSecondary)),
              ],
            ],
          ),
          if (state.hasActiveFilters) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: _activeFilterChips(state)),
          ],
        ],
      ),
    );
  }

  String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  List<Widget> _activeFilterChips(SalesReturnsListState state) {
    final notifier = ref.read(salesReturnsListProvider.notifier);
    final chips = <Widget>[];

    void add(String label, String key) => chips.add(
          InputChip(
            label: Text(label, style: const TextStyle(fontSize: 11)),
            labelStyle: TextStyle(
                color: AppColors.primary, fontWeight: FontWeight.w700),
            deleteIcon: const Icon(Icons.close_rounded, size: 14),
            onDeleted: () => notifier.removeFilter(key),
            backgroundColor: AppColors.primary.withValues(alpha: 0.08),
            side: BorderSide(color: AppColors.primary.withValues(alpha: 0.35)),
            visualDensity: VisualDensity.compact,
          ),
        );

    if (state.hasRange) {
      final from = state.fromDate;
      final to = state.toDate;
      final text = (from != null && to != null)
          ? '${_fmt(from)} — ${_fmt(to)}'
          : from != null
          ? 'من ${_fmt(from)}'
          : 'إلى ${_fmt(to!)}';
      add(text, 'date');
    }
    if (state.billType != null) add('نوع ${state.billType}', 'billType');
    if (state.minAmount != null || state.maxAmount != null) {
      add('مبلغ ${state.minAmount ?? '—'} – ${state.maxAmount ?? '—'}', 'amount');
    }
    if (state.branch != null) add('فرع ${state.branch}', 'branch');
    if (state.year != null) add('سنة ${state.year}', 'year');

    chips.add(ActionChip(
      label: const Text('مسح الكل', style: TextStyle(fontSize: 11)),
      onPressed: () => notifier.clearFilters(),
      backgroundColor: AppColors.surfaceSubtle,
      side: const BorderSide(color: AppColors.border),
      visualDensity: VisualDensity.compact,
    ));
    return chips;
  }

  Future<void> _openFilterSheet() async {
    final state = ref.read(salesReturnsListProvider);
    final options =
        ref.read(salesReturnFilterOptionsProvider).value ?? SalesFilterOptions.empty;
    final result = await showModalBottomSheet<SalesReturnFilterResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => SalesReturnFilterSheet(
        initial: SalesReturnFilterResult(
          from: state.fromDate,
          to: state.toDate,
          billType: state.billType,
          min: state.minAmount,
          max: state.maxAmount,
          branch: state.branch,
          year: state.year,
        ),
        options: options,
      ),
    );

    if (result == null || !mounted) return;
    await ref.read(salesReturnsListProvider.notifier).applyFilters(
      from: result.from,
      to: result.to,
      billType: result.billType,
      min: result.min,
      max: result.max,
      branch: result.branch,
      year: result.year,
    );
  }

  Future<void> _openSortSheet() async {
    final state = ref.read(salesReturnsListProvider);
    final result = await showModalBottomSheet<SalesSortResult>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => SalesSortSheet(
        options: _sortOptions,
        currentKey: state.sortField.key,
        desc: state.sortDesc,
      ),
    );

    if (result == null || !mounted) return;
    await ref.read(salesReturnsListProvider.notifier).setSortDirection(
      SalesReturnSortField.fromKey(result.key),
      result.desc,
    );
  }

  Widget _buildContent(
    SalesReturnsListState state,
    ({bool create, bool update, bool delete}) auth,
  ) {
    if (state.isLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 14),
            Text('جارٍ تحميل مردودات المبيعات...',
                style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
          ],
        ),
      );
    }

    if (state.error != null && state.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off_rounded, size: 52, color: AppColors.error),
              const SizedBox(height: 14),
              Text(state.error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => ref.read(salesReturnsListProvider.notifier).refresh(),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('إعادة المحاولة'),
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary, foregroundColor: Colors.white),
              ),
            ],
          ),
        ),
      );
    }

    if (state.isEmpty) return _buildEmptyState(state);

    return RefreshIndicator(
      onRefresh: () => ref.read(salesReturnsListProvider.notifier).refresh(),
      child: ListView.separated(
        controller: _scrollCtrl,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 80),
        itemCount: state.items.length + (state.hasMore ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (_, index) {
          if (index >= state.items.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Center(
                child: state.isLoadingMore
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : TextButton(
                        onPressed: () =>
                            ref.read(salesReturnsListProvider.notifier).loadMore(),
                        child: const Text('تحميل المزيد',
                            style: TextStyle(fontSize: 12)),
                      ),
              ),
            );
          }
          final returnItem = state.items[index];
          return SalesReturnCard(
            returnItem: returnItem,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => SalesReturnViewScreen(returnKey: returnItem.key),
              ),
            ),
            actions: _cardActions(returnItem, auth),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState(SalesReturnsListState state) {
    final (icon, title, description) = switch (state) {
      final s when s.query.isNotEmpty => (
        Icons.search_off_rounded,
        'لا نتائج للبحث',
        'لم تُطابق «${s.query}» أي مردود.',
      ),
      final s when s.hasActiveFilters => (
        Icons.filter_alt_off_rounded,
        'لا مردودات مطابقة للفلاتر',
        'لا توجد مردودات تطابق الفلاتر المحددة. وسّع النطاق أو امسح بعض الفلاتر.',
      ),
      _ => (
        Icons.assignment_return_rounded,
        'لا توجد مردودات مبيعات',
        'لم تُسجَّل أي مردودات مبيعات بعد في النظام.',
      ),
    };

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: AppColors.textMuted),
            const SizedBox(height: 14),
            Text(title,
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 6),
            Text(description,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
            if (state.query.isNotEmpty || state.hasActiveFilters) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () {
                  _searchCtrl.clear();
                  ref.read(salesReturnsListProvider.notifier).clearFilters();
                },
                icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
                label: const Text('مسح البحث والفلتر'),
                style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.border)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

