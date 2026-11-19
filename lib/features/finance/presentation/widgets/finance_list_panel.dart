import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/finance_document_key.dart';
import '../providers/finance_providers.dart';

/// Shared paging UI. The filter/sort/refresh controls live in the screen's app bar
/// (`FinanceListActions`), so the strip above the cards carries search only.
class FinanceListPanel<T> extends StatefulWidget {
  final FinanceListState<T> state;
  final FinancePagedNotifier<T> notifier;
  final EntryStatus? status;
  final VoucherDirection? direction;
  final Widget Function(T) cardBuilder;
  final List<Widget> createActions;
  const FinanceListPanel({
    super.key,
    required this.state,
    required this.notifier,
    required this.cardBuilder,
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

  void _reset() {
    _search.clear();
    widget.notifier.search('');
    widget.notifier.clearFilters();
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
          SliverToBoxAdapter(child: _searchBar()),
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
                        state.error != null
                            ? Icons.wifi_off
                            : Icons.search_off,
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
                      if (state.query.filters.differsFrom(
                            widget.notifier.defaultFilters,
                          ) ||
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
                      padding: const EdgeInsets.only(bottom: 8),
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

  /// البحث وزرّا الإنشاء وعدد النتائج — الفلترة والترتيب والتحديث صارت في الشريط العلوي
  /// Search, the create buttons and the result count. Filtering, sorting and refreshing moved
  /// to the app bar, so this strip is a single field plus one compact row.
  Widget _searchBar() {
    final state = widget.state;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _search,
            onChanged: widget.notifier.search,
            decoration: InputDecoration(
              labelText: 'البحث بالرقم أو البيان',
              isDense: true,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: state.query.search.isEmpty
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
          if (widget.createActions.isNotEmpty || state.total > 0) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ...widget.createActions,
                Text(
                  'النتائج: ${state.total}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
