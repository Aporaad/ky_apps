import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../data/models/finance_document_key.dart';
import '../../data/models/finance_list_query.dart';
import '../providers/finance_providers.dart';
import 'finance_filter_sheet.dart';
import 'finance_sort_sheet.dart';

enum FinanceOutput { print, pdf, excel }

typedef FinanceListOutput =
    void Function(FinanceListQuery query, FinanceOutput output);

/// Shared paging UI: the toolbar scrolls too, so large text and landscape stay usable.
class FinanceListPanel<T> extends StatefulWidget {
  final FinanceListState<T> state;
  final FinancePagedNotifier<T> notifier;
  final String module;
  final EntryStatus? status;
  final VoucherDirection? direction;
  final Widget Function(T) cardBuilder;
  final List<Widget> createActions;
  final FinanceListOutput onOutput;
  const FinanceListPanel({
    super.key,
    required this.state,
    required this.notifier,
    required this.module,
    required this.cardBuilder,
    required this.onOutput,
    this.createActions = const [],
    this.status,
    this.direction,
  });

  @override
  State<FinanceListPanel<T>> createState() => _FinanceListPanelState<T>();
}

class _FinanceListPanelState<T> extends State<FinanceListPanel<T>> {
  final _scroll = ScrollController();
  late final _search = TextEditingController(text: widget.state.query.search);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_loadMore);
  }

  @override
  void didUpdateWidget(covariant FinanceListPanel<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final value = widget.state.query.search;
    if (_search.text.trim() != value) _search.text = value;
  }

  void _loadMore() {
    if (_scroll.hasClients &&
        _scroll.position.extentAfter < 300 &&
        widget.state.error == null) {
      widget.notifier.loadMore();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _filter() async {
    final value = await showModalBottomSheet<FinanceFilters>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      builder:
          (_) => FinanceFilterSheet(
            initial: widget.state.query.filters,
            status: widget.status,
            direction: widget.direction,
          ),
    );
    if (mounted && value != null) await widget.notifier.applyFilters(value);
  }

  Future<void> _sort() async {
    final value = await showModalBottomSheet<FinanceSortResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      builder:
          (_) => FinanceSortSheet(
            query: widget.state.query,
            allowName: widget.direction != null,
          ),
    );
    if (mounted && value != null) {
      await widget.notifier.setSort(value.field, value.descending);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return RefreshIndicator(
      onRefresh: widget.notifier.load,
      child: CustomScrollView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: _toolbar()),
          if (state.isLoading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (state.items.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        state.error != null ? Icons.wifi_off : Icons.search_off,
                        size: 44,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        state.error ?? 'لا توجد نتائج مطابقة',
                        textAlign: TextAlign.center,
                      ),
                      TextButton(
                        onPressed: widget.notifier.load,
                        child: const Text('إعادة المحاولة'),
                      ),
                      if (state.query.filters.isActive ||
                          state.query.search.isNotEmpty)
                        TextButton(
                          onPressed: _reset,
                          child: const Text('مسح البحث والفلاتر'),
                        ),
                    ],
                  ),
                ),
              ),
            )
          else ...[
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              sliver: SliverList.builder(
                itemCount: state.items.length,
                itemBuilder:
                    (_, index) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: widget.cardBuilder(state.items[index]),
                    ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    if (state.error != null)
                      Text(
                        state.error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.error),
                      ),
                    if (state.isLoadingMore)
                      const CircularProgressIndicator()
                    else if (state.hasMore)
                      TextButton(
                        onPressed: widget.notifier.loadMore,
                        child: Text(
                          state.error == null
                              ? 'تحميل المزيد'
                              : 'إعادة المحاولة',
                        ),
                      )
                    else if (state.error != null)
                      TextButton(
                        onPressed: widget.notifier.load,
                        child: const Text('إعادة المحاولة'),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _reset() {
    _search.clear();
    widget.notifier.search('');
    widget.notifier.clearFilters();
  }

  Widget _toolbar() {
    final state = widget.state;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _search,
            onChanged: widget.notifier.search,
            decoration: InputDecoration(
              labelText: 'البحث بالرقم أو البيان',
              prefixIcon: const Icon(Icons.search),
              suffixIcon:
                  state.query.search.isEmpty
                      ? null
                      : IconButton(
                        tooltip: 'مسح البحث',
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _search.clear();
                          widget.notifier.search('');
                        },
                      ),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _filter,
                icon: const Icon(Icons.filter_alt_outlined),
                label: Text(
                  state.query.filters.isActive ? 'الفلاتر مفعّلة' : 'فلترة',
                ),
              ),
              OutlinedButton.icon(
                onPressed: _sort,
                icon: Icon(state.query.descending ? Icons.south : Icons.north),
                label: Text('ترتيب: ${state.query.sort.label}'),
              ),
              IconButton(
                tooltip: 'تحديث',
                onPressed: widget.notifier.load,
                icon: const Icon(Icons.refresh),
              ),
              Text('النتائج: ${state.total}'),
              if (state.query.filters.isActive)
                TextButton(
                  onPressed: widget.notifier.clearFilters,
                  child: const Text('مسح الفلاتر'),
                ),
              ...widget.createActions,
              PermissionGate(
                code: '${widget.module}.print',
                child: IconButton(
                  tooltip: 'طباعة القائمة',
                  icon: const Icon(Icons.print_outlined),
                  onPressed:
                      state.isLoading || state.items.isEmpty
                          ? null
                          : () =>
                              widget.onOutput(state.query, FinanceOutput.print),
                ),
              ),
              PermissionGate(
                code: '${widget.module}.export',
                child: PopupMenuButton<FinanceOutput>(
                  tooltip: 'تصدير القائمة',
                  icon: const Icon(Icons.file_download_outlined),
                  enabled: !state.isLoading && state.items.isNotEmpty,
                  onSelected: (output) => widget.onOutput(state.query, output),
                  itemBuilder:
                      (_) => const [
                        PopupMenuItem(
                          value: FinanceOutput.pdf,
                          child: Text('PDF'),
                        ),
                        PopupMenuItem(
                          value: FinanceOutput.excel,
                          child: Text('Excel'),
                        ),
                      ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
