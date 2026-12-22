import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/finance_form_models.dart';
import '../../data/models/finance_list_query.dart';
import '../../data/models/finance_parse.dart';
import '../../data/models/finance_reference_model.dart';
import '../../data/models/finance_search_result_model.dart';
import '../../data/models/journal_entry_model.dart';
import '../../data/models/voucher_model.dart';
import '../../data/models/worker_account_model.dart';
import '../../data/repositories/finance_repository.dart';

final financeRepositoryProvider = Provider<FinanceRepository>((ref) {
  // Shared-device logout/login invalidates every dependent finance cache.
  ref.watch(
    authNotifierProvider.select(
      (auth) => (auth.isAuthenticated, auth.user?.id),
    ),
  );
  return FinanceRepository(client: ref.watch(dioClientProvider));
});

class FinanceListState<T> {
  final List<T> items;
  final FinanceListQuery query;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;
  final int page;
  final int total;
  final bool hasMore;
  const FinanceListState({
    this.items = const [],
    this.query = const FinanceListQuery(),
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
    this.page = 0,
    this.total = 0,
    this.hasMore = false,
  });
  bool get isEmpty => !isLoading && error == null && items.isEmpty;

  FinanceListState<T> copyWith({
    List<T>? items,
    FinanceListQuery? query,
    bool? isLoading,
    bool? isLoadingMore,
    String? Function()? error,
    int? page,
    int? total,
    bool? hasMore,
  }) => FinanceListState<T>(
    items: items == null ? this.items : List.unmodifiable(items),
    query: query ?? this.query,
    isLoading: isLoading ?? this.isLoading,
    isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    error: error == null ? this.error : error(),
    page: page ?? this.page,
    total: total ?? this.total,
    hasMore: hasMore ?? this.hasMore,
  );
}

/// One race/cancellation policy for all six entry/voucher list variants.
abstract class FinancePagedNotifier<T> extends Notifier<FinanceListState<T>> {
  Timer? _debounce;
  CancelToken? _cancelToken;
  int _searchVersion = 0;
  static const pageSize = 20;

  Future<FinancePage<T>> fetchPage(
    FinanceRepository repository,
    FinanceListQuery query,
    int page,
    CancelToken token,
  );
  Object identity(T item);

  /// الفلاتر التي تُفتح بها القائمة لأول مرة، وهي التي يُعاد إليها عند «مسح الفلاتر»
  /// The criteria a list opens with — and the ones "clear filters" returns to. A list may
  /// legitimately start already narrowed, so clearing must not mean "show everything".
  FinanceFilters get defaultFilters => const FinanceFilters();

  @override
  FinanceListState<T> build() {
    ref.watch(financeRepositoryProvider);
    final version = ++_searchVersion;
    ref.onDispose(_cancelWork);
    Future.microtask(() {
      if (ref.mounted && version == _searchVersion) load();
    });
    return FinanceListState<T>(
      query: FinanceListQuery(filters: defaultFilters),
      isLoading: true,
    );
  }

  void _cancelWork() {
    _searchVersion++;
    _debounce?.cancel();
    _cancelToken?.cancel('finance-query-replaced');
  }

  void search(String value) {
    final query = value.trim();
    if (query == state.query.search) return;
    _cancelWork();
    state = FinanceListState<T>(
      query: state.query.copyWith(search: query),
      isLoading: true,
    );
    _debounce = Timer(const Duration(milliseconds: 300), load);
  }

  Future<void> applyFilters(FinanceFilters filters) async {
    final error = filters.validationError;
    if (error != null) {
      state = state.copyWith(error: () => error);
      return;
    }
    _cancelWork();
    state = FinanceListState<T>(
      query: state.query.copyWith(filters: filters),
      isLoading: true,
    );
    await load();
  }

  Future<void> setSort(FinanceSortField field, bool descending) async {
    _cancelWork();
    state = FinanceListState<T>(
      query: state.query.copyWith(sort: field, descending: descending),
      isLoading: true,
    );
    await load();
  }

  Future<void> clearFilters() => applyFilters(defaultFilters);
  Future<void> load() async {
    _debounce?.cancel();
    await _fetch(1, append: false);
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    await _fetch(state.page + 1, append: true);
  }

  Future<void> _fetch(int page, {required bool append}) async {
    _cancelToken?.cancel('finance-request-replaced');
    final token = _cancelToken = CancelToken();
    final version = ++_searchVersion;
    final query = state.query;
    state = state.copyWith(
      isLoading: !append,
      isLoadingMore: append,
      error: () => null,
    );
    try {
      final result = await fetchPage(
        ref.read(financeRepositoryProvider),
        query,
        page,
        token,
      );
      if (!ref.mounted || token.isCancelled || version != _searchVersion) {
        return;
      }
      final merged = <Object, T>{
        if (append)
          for (final item in state.items) identity(item): item,
        for (final item in result.items) identity(item): item,
      };
      state = state.copyWith(
        items: merged.values.toList(),
        isLoading: false,
        isLoadingMore: false,
        page: result.page,
        total: result.total,
        hasMore: result.hasMore,
      );
    } on FinanceCancelled {
      if (ref.mounted && version == _searchVersion) {
        state = state.copyWith(isLoading: false, isLoadingMore: false);
      }
    } catch (error) {
      if (!ref.mounted || token.isCancelled || version != _searchVersion) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        error: () => error.toString(),
      );
    }
  }
}

class JournalEntriesNotifier extends FinancePagedNotifier<JournalEntrySummary> {
  final EntryStatus status;
  JournalEntriesNotifier(this.status);
  @override
  Object identity(JournalEntrySummary item) => item.key;

  // القيود المرحّلة والمؤقتة معاً تبدأ يدوية: قيود النظام الآخر تُعرض فقط عند طلبها صراحة
  // Both posted and temporary lists start manual-only; foreign-system entries appear on demand.
  @override
  FinanceFilters get defaultFilters => FinanceFilters.manualEntries;
  @override
  Future<FinancePage<JournalEntrySummary>> fetchPage(
    FinanceRepository repository,
    FinanceListQuery query,
    int page,
    CancelToken token,
  ) => repository.fetchEntries(
    status,
    query: query,
    page: page,
    limit: FinancePagedNotifier.pageSize,
    cancelToken: token,
  );
}

final journalEntriesProvider = NotifierProvider.autoDispose.family<
  JournalEntriesNotifier,
  FinanceListState<JournalEntrySummary>,
  EntryStatus
>(JournalEntriesNotifier.new);

class VouchersNotifier extends FinancePagedNotifier<VoucherSummary> {
  final VoucherListKey key;
  VouchersNotifier(this.key);
  @override
  Object identity(VoucherSummary item) => item.key;

  // الارتباط بفاتورة يُسجَّل على القبض وحده؛ سندات الصرف لا تحمل رقم فاتورة أصلاً
  // Only receipts can carry an invoice link — payment vouchers never store a bill number.
  @override
  FinanceFilters get defaultFilters =>
      key.direction == VoucherDirection.receipt
          ? FinanceFilters.unlinkedVouchers
          : const FinanceFilters();
  @override
  Future<FinancePage<VoucherSummary>> fetchPage(
    FinanceRepository repository,
    FinanceListQuery query,
    int page,
    CancelToken token,
  ) => repository.fetchVouchers(
    key,
    query: query,
    page: page,
    limit: FinancePagedNotifier.pageSize,
    cancelToken: token,
  );
}

class WorkerWithdrawalsNotifier extends FinancePagedNotifier<VoucherSummary> {
  @override
  Object identity(VoucherSummary item) => item.key;

  @override
  Future<FinancePage<VoucherSummary>> fetchPage(
    FinanceRepository repository,
    FinanceListQuery query,
    int page,
    CancelToken token,
  ) => repository.fetchWorkerWithdrawals(
    query: query,
    page: page,
    limit: FinancePagedNotifier.pageSize,
    cancelToken: token,
  );
}

final vouchersProvider = NotifierProvider.autoDispose
    .family<VouchersNotifier, FinanceListState<VoucherSummary>, VoucherListKey>(
      VouchersNotifier.new,
    );

final workerWithdrawalsProvider = NotifierProvider.autoDispose<
  WorkerWithdrawalsNotifier,
  FinanceListState<VoucherSummary>
>(WorkerWithdrawalsNotifier.new);

final financeReferenceProvider = FutureProvider.autoDispose<FinanceReference>((
  ref,
) {
  final repository = ref.watch(financeRepositoryProvider);
  final token = CancelToken();
  ref.onDispose(token.cancel);
  return repository.fetchReference(cancelToken: token);
});
final entryDetailProvider = FutureProvider.autoDispose
    .family<JournalEntryDetail, EntryKey>((ref, key) {
      final repository = ref.watch(financeRepositoryProvider);
      final token = CancelToken();
      ref.onDispose(token.cancel);
      return repository.fetchEntry(key, cancelToken: token);
    });
final voucherDetailProvider = FutureProvider.autoDispose
    .family<VoucherDetail, VoucherKey>((ref, key) {
      final repository = ref.watch(financeRepositoryProvider);
      final token = CancelToken();
      ref.onDispose(token.cancel);
      return repository.fetchVoucher(key, cancelToken: token);
    });

final workerWithdrawalDetailProvider = FutureProvider.autoDispose
    .family<VoucherDetail, ({int no, int year})>((ref, key) {
      final repository = ref.watch(financeRepositoryProvider);
      final token = CancelToken();
      ref.onDispose(token.cancel);
      return repository.fetchWorkerWithdrawal(key.no, key.year, cancelToken: token);
    });

/// Lookup sheets supply their debounced text; closing a sheet cancels its requests.
final financeAccountsProvider = FutureProvider.autoDispose
    .family<List<FinanceAccount>, String>((ref, query) {
      final repository = ref.watch(financeRepositoryProvider);
      final token = CancelToken();
      ref.onDispose(token.cancel);
      return repository.fetchAccounts(query, cancelToken: token);
    });
final financeWorkerAccountsProvider = FutureProvider.autoDispose<List<WorkerAccount>>((ref) {
  final repository = ref.watch(financeRepositoryProvider);
  final token = CancelToken();
  ref.onDispose(token.cancel);
  return repository.fetchWorkerAccounts(cancelToken: token);
});
final financeCustomersProvider = FutureProvider.autoDispose
    .family<List<FinanceCustomer>, String>((ref, query) {
      final repository = ref.watch(financeRepositoryProvider);
      final token = CancelToken();
      ref.onDispose(token.cancel);
      return repository.fetchCustomers(query, cancelToken: token);
    });

class FinanceSearchState {
  final List<FinanceSearchResult> items;
  final bool isLoading;
  final bool hasSearched;
  final String? error;
  const FinanceSearchState({
    this.items = const [],
    this.isLoading = false,
    this.hasSearched = false,
    this.error,
  });
}

class FinanceSearchNotifier extends Notifier<FinanceSearchState> {
  CancelToken? _token;
  int _version = 0;
  @override
  FinanceSearchState build() {
    ref.watch(financeRepositoryProvider);
    ref.onDispose(() {
      _version++;
      _token?.cancel();
    });
    return const FinanceSearchState();
  }

  Future<void> search(FinanceSearchQuery query) async {
    _token?.cancel();
    final version = ++_version;
    final token = _token = CancelToken();
    final error = query.validationError;
    if (error != null) {
      state = FinanceSearchState(hasSearched: true, error: error);
      return;
    }
    state = const FinanceSearchState(isLoading: true, hasSearched: true);
    try {
      final rows = await ref
          .read(financeRepositoryProvider)
          .search(query, cancelToken: token);
      if (!ref.mounted || token.isCancelled || version != _version) return;
      state = FinanceSearchState(
        items: List.unmodifiable(rows),
        hasSearched: true,
      );
    } on FinanceCancelled {
      if (ref.mounted && version == _version) {
        state = const FinanceSearchState();
      }
    } catch (error) {
      if (!ref.mounted || token.isCancelled || version != _version) return;
      state = FinanceSearchState(hasSearched: true, error: error.toString());
    }
  }
}

final financeSearchProvider =
    NotifierProvider.autoDispose<FinanceSearchNotifier, FinanceSearchState>(
      FinanceSearchNotifier.new,
    );

/// Mutations invalidate affected list/detail families only after confirmed success.
class FinanceMutations extends Notifier<AsyncValue<void>> {
  CancelToken? _token;
  @override
  AsyncValue<void> build() {
    ref.watch(financeRepositoryProvider);
    ref.onDispose(() => _token?.cancel());
    return const AsyncData(null);
  }

  Future<T?> _run<T>(
    Future<T> Function(FinanceRepository, CancelToken) action,
    void Function(T) invalidate,
  ) async {
    if (state.isLoading) return null;
    final token = _token = CancelToken();
    state = const AsyncLoading();
    try {
      final value = await action(ref.read(financeRepositoryProvider), token);
      if (!ref.mounted || token.isCancelled) return null;
      invalidate(value);
      state = const AsyncData(null);
      return value;
    } on FinanceCancelled {
      if (ref.mounted && !token.isCancelled) state = const AsyncData(null);
    } catch (error, stack) {
      if (ref.mounted && !token.isCancelled) state = AsyncError(error, stack);
    }
    return null;
  }

  void _entriesChanged(EntryKey key) {
    ref.invalidate(journalEntriesProvider);
    ref.invalidate(entryDetailProvider(key));
  }

  void _vouchersChanged(VoucherKey key) {
    ref.invalidate(vouchersProvider);
    ref.invalidate(voucherDetailProvider(key));
    ref.invalidate(journalEntriesProvider);
    ref.invalidate(entryDetailProvider);
  }

  Future<EntryKey?> saveEntry(EntryFormData form, {EntryKey? existing}) => _run(
    (repo, token) =>
        repo.saveEntry(form, existing: existing, cancelToken: token),
    _entriesChanged,
  );
  Future<EntryKey?> postEntry(int entryNo) =>
      _run((repo, token) => repo.postEntry(entryNo, cancelToken: token), (key) {
        _entriesChanged(key);
        ref.invalidate(
          entryDetailProvider((status: EntryStatus.temp, entryNo: entryNo)),
        );
      });
  Future<bool?> deleteEntry(EntryKey key) => _run((repo, token) async {
    await repo.deleteEntry(key, cancelToken: token);
    return true;
  }, (_) => _entriesChanged(key));
  Future<VoucherKey?> saveVoucher(
    VoucherFormData form, {
    VoucherKey? existing,
  }) => _run(
    (repo, token) =>
        repo.saveVoucher(form, existing: existing, cancelToken: token),
    _vouchersChanged,
  );
  Future<bool?> deleteVoucher(VoucherKey key) => _run((repo, token) async {
    await repo.deleteVoucher(key, cancelToken: token);
    return true;
  }, (_) => _vouchersChanged(key));
}

final financeMutationsProvider =
    NotifierProvider.autoDispose<FinanceMutations, AsyncValue<void>>(
      FinanceMutations.new,
    );
