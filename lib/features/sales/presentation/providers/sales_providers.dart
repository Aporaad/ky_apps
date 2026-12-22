import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/sales_filter_options_model.dart';
import '../../data/models/sales_invoice_detail_model.dart';
import '../../data/models/sales_invoice_summary_model.dart';
import '../../data/models/sales_report_model.dart';
import '../../data/models/sales_return_model.dart';
import '../../data/repositories/sales_repository.dart';

// ================================================================
// المستودع / the repository
// ================================================================

/// مزود مستودع المبيعات — عميل Dio المركزي.
/// The sales repository provider — the shared Dio client.
final salesRepositoryProvider = Provider<SalesRepository>((ref) {
  return SalesRepository(client: ref.watch(dioClientProvider));
});

// ================================================================
// قائمة الفواتير / the invoice list
// ================================================================

/// حالة قائمة فواتير المبيعات: بحث، فلاتر، فرز، وتصفح لانهائي.
/// The invoice-list state: search, filters, sort and infinite paging.
class SalesInvoicesListState {
  final List<SalesInvoiceSummary> items;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;
  final String query;
  final DateTime? fromDate;
  final DateTime? toDate;
  final int? billType;
  final String? paymentStatus;
  final String? paymentMethod;
  final double? minAmount;
  final double? maxAmount;
  final int? branch;
  final int? year;
  final SalesInvoiceSortField sortField;
  final bool sortDesc;
  final int page;
  final bool hasMore;
  final int total;

  const SalesInvoicesListState({
    this.items = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
    this.query = '',
    this.fromDate,
    this.toDate,
    this.billType,
    this.paymentStatus,
    this.paymentMethod,
    this.minAmount,
    this.maxAmount,
    this.branch,
    this.year,
    this.sortField = SalesInvoiceSortField.date,
    this.sortDesc = true,
    this.page = 1,
    this.hasMore = false,
    this.total = 0,
  });

  bool get hasRange => fromDate != null || toDate != null;

  bool get hasAmountRange => minAmount != null || maxAmount != null;

  bool get hasActiveFilters =>
      hasRange ||
      billType != null ||
      paymentStatus != null ||
      paymentMethod != null ||
      hasAmountRange ||
      branch != null ||
      year != null;

  int get activeFilterCount =>
      (hasRange ? 1 : 0) +
      (billType != null ? 1 : 0) +
      (paymentStatus != null ? 1 : 0) +
      (paymentMethod != null ? 1 : 0) +
      (hasAmountRange ? 1 : 0) +
      (branch != null ? 1 : 0) +
      (year != null ? 1 : 0);

  bool get isEmpty => !isLoading && error == null && items.isEmpty;
}

/// إدارة قائمة الفواتير: تحميل أول، بحث مؤجَّل، فلاتر، فرز، تحميل المزيد.
/// The invoice-list manager: first load, debounced search, filters, sort and load-more.
class SalesInvoicesListNotifier extends Notifier<SalesInvoicesListState> {
  static const int pageSize = 20;
  static const Duration debounce = Duration(milliseconds: 300);

  Timer? _debounceTimer;
  CancelToken? _cancelToken;

  @override
  SalesInvoicesListState build() {
    // لا طلب داخل build: الشاشة تطلب التحميل الأول في initState مرة واحدة.
    // No request inside build: the screen asks for the first load once in initState.
    ref.onDispose(() {
      _debounceTimer?.cancel();
      _cancelToken?.cancel();
    });
    return const SalesInvoicesListState(isLoading: true);
  }

  SalesRepository get _repo => ref.read(salesRepositoryProvider);

  /// معايير الفلترة الحالية — تُستهلك في لوحة الفلترة وحوار التقرير معاً.
  /// The current filter criteria — consumed together by the filter sheet and the report dialog.
  ({
    DateTime? from,
    DateTime? to,
    int? billType,
    String? paymentStatus,
    String? paymentMethod,
    double? min,
    double? max,
    int? branch,
    int? year,
  }) get criteria {
    final s = state;
    return (
      from: s.fromDate,
      to: s.toDate,
      billType: s.billType,
      paymentStatus: s.paymentStatus,
      paymentMethod: s.paymentMethod,
      min: s.minAmount,
      max: s.maxAmount,
      branch: s.branch,
      year: s.year,
    );
  }

  Future<void> load() async {
    _debounceTimer?.cancel();
    await _fetch(page: 1);
  }

  Future<void> refresh() async {
    state = _copyBase(state, items: const [], error: () => null);
    await load();
  }

  void search(String query) {
    final trimmed = query.trim();
    if (trimmed == state.query) return;
    state = _copyBase(state, query: trimmed);
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, () => _fetch(page: 1));
  }

  Future<void> clearFilters() async {
    _debounceTimer?.cancel();
    state = SalesInvoicesListState(
      query: state.query,
      sortField: state.sortField,
      sortDesc: state.sortDesc,
      isLoading: true,
    );
    await _fetch(page: 1);
  }

  /// تفريغ البحث والفلاتر عند مغادرة القسم — المزود يعيش خارج الشاشة.
  /// Clear search and filters on section exit — the provider outlives the screen.
  void resetTransient({bool reload = false}) {
    _debounceTimer?.cancel();
    _cancelToken?.cancel('screen-exited');
    state = const SalesInvoicesListState(isLoading: true);
    if (reload) Future.microtask(load);
  }

  /// تطبيق كل الفلاتر دفعة واحدة ثم إعادة التحميل. null يعني «الكل».
  /// Apply every filter at once, then reload. A null value means "all".
  Future<void> applyFilters({
    DateTime? from,
    DateTime? to,
    int? billType,
    String? paymentStatus,
    String? paymentMethod,
    double? min,
    double? max,
    int? branch,
    int? year,
  }) async {
    _debounceTimer?.cancel();
    state = SalesInvoicesListState(
      query: state.query,
      fromDate: from,
      toDate: to,
      billType: billType,
      paymentStatus: paymentStatus,
      paymentMethod: paymentMethod,
      minAmount: min,
      maxAmount: max,
      branch: branch,
      year: year,
      sortField: state.sortField,
      sortDesc: state.sortDesc,
      isLoading: true,
    );
    await _fetch(page: 1);
  }

  Future<void> setSortDirection(SalesInvoiceSortField field, bool desc) async {
    if (field == state.sortField && desc == state.sortDesc) return;
    _debounceTimer?.cancel();
    state = _copyBase(state, sortField: field, sortDesc: desc, loading: true);
    await _fetch(page: 1);
  }

  /// إزالة فلتر واحد باسمه — تُستخدم من شرائح الفلاتر النشطة.
  /// Remove one filter by name — used by the active-filter chips.
  Future<void> removeFilter(String key) async {
    final c = criteria;
    await applyFilters(
      from: key == 'date' ? null : c.from,
      to: key == 'date' ? null : c.to,
      billType: key == 'billType' ? null : c.billType,
      paymentStatus: key == 'paymentStatus' ? null : c.paymentStatus,
      paymentMethod: key == 'paymentMethod' ? null : c.paymentMethod,
      min: key == 'amount' ? null : c.min,
      max: key == 'amount' ? null : c.max,
      branch: key == 'branch' ? null : c.branch,
      year: key == 'year' ? null : c.year,
    );
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    await _fetch(page: state.page + 1, append: true);
  }

  String get _fingerprint =>
      '${state.query}|${state.fromDate}|${state.toDate}|${state.billType}|'
      '${state.paymentStatus}|${state.paymentMethod}|${state.minAmount}|'
      '${state.maxAmount}|${state.branch}|${state.year}|${state.sortField.key}|${state.sortDesc}';

  Future<void> _fetch({required int page, bool append = false}) async {
    _cancelToken?.cancel();
    final token = CancelToken();
    _cancelToken = token;
    final fingerprint = '$_fingerprint|$page';

    state = append
        ? _copyBase(state, loadingMore: true, error: () => null)
        : _copyBase(state, loading: true, loadingMore: false, error: () => null);

    try {
      final result = await _repo.fetchInvoices(
        search: state.query,
        fromDate: state.fromDate,
        toDate: state.toDate,
        billType: state.billType,
        paymentStatus: state.paymentStatus,
        paymentMethod: state.paymentMethod,
        minAmount: state.minAmount,
        maxAmount: state.maxAmount,
        branch: state.branch,
        year: state.year,
        sort: state.sortField,
        sortDesc: state.sortDesc,
        page: page,
        limit: pageSize,
        cancelToken: token,
      );

      if (fingerprint != '$_fingerprint|$page') {
        state = _copyBase(state, loading: false, loadingMore: false);
        return;
      }

      state = SalesInvoicesListState(
        items: append ? [...state.items, ...result.items] : result.items,
        query: state.query,
        fromDate: state.fromDate,
        toDate: state.toDate,
        billType: state.billType,
        paymentStatus: state.paymentStatus,
        paymentMethod: state.paymentMethod,
        minAmount: state.minAmount,
        maxAmount: state.maxAmount,
        branch: state.branch,
        year: state.year,
        sortField: state.sortField,
        sortDesc: state.sortDesc,
        page: result.page,
        hasMore: result.hasMore,
        total: result.total,
      );
    } catch (e) {
      if (e is DioException && CancelToken.isCancel(e)) return;
      if (fingerprint != '$_fingerprint|$page') return;
      state = _copyBase(
        state,
        loading: false,
        loadingMore: false,
        error: () => e is SalesException
            ? e.displayMessage
            : 'تعذّر تحميل فواتير المبيعات — أعد المحاولة',
      );
    }
  }

  SalesInvoicesListState _copyBase(
    SalesInvoicesListState s, {
    List<SalesInvoiceSummary>? items,
    String? query,
    SalesInvoiceSortField? sortField,
    bool? sortDesc,
    bool? loading,
    bool? loadingMore,
    String? Function()? error,
  }) {
    return SalesInvoicesListState(
      items: items ?? s.items,
      isLoading: loading ?? s.isLoading,
      isLoadingMore: loadingMore ?? s.isLoadingMore,
      error: error != null ? error() : s.error,
      query: query ?? s.query,
      fromDate: s.fromDate,
      toDate: s.toDate,
      billType: s.billType,
      paymentStatus: s.paymentStatus,
      paymentMethod: s.paymentMethod,
      minAmount: s.minAmount,
      maxAmount: s.maxAmount,
      branch: s.branch,
      year: s.year,
      sortField: sortField ?? s.sortField,
      sortDesc: sortDesc ?? s.sortDesc,
      page: s.page,
      hasMore: s.hasMore,
      total: s.total,
    );
  }
}

final salesInvoicesListProvider =
    NotifierProvider<SalesInvoicesListNotifier, SalesInvoicesListState>(
      SalesInvoicesListNotifier.new,
    );

final salesInvoiceFilterOptionsProvider =
    FutureProvider<SalesFilterOptions>((ref) async {
      final token = CancelToken();
      ref.onDispose(token.cancel);
      return ref
          .read(salesRepositoryProvider)
          .fetchInvoiceFilterOptions(cancelToken: token);
    });

final salesInvoiceDetailProvider =
    FutureProvider.autoDispose.family<SalesInvoiceDetail, SalesBillKey>((
      ref,
      key,
    ) async {
      final token = CancelToken();
      ref.onDispose(token.cancel);
      return ref
          .read(salesRepositoryProvider)
          .fetchInvoice(key.billNo, key.year, cancelToken: token);
    });

// ================================================================
// قائمة المردودات / the returns list
// ================================================================

class SalesReturnsListState {
  final List<SalesReturnSummary> items;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;
  final String query;
  final DateTime? fromDate;
  final DateTime? toDate;
  final int? billType;
  final double? minAmount;
  final double? maxAmount;
  final int? branch;
  final int? year;
  final SalesReturnSortField sortField;
  final bool sortDesc;
  final int page;
  final bool hasMore;
  final int total;

  const SalesReturnsListState({
    this.items = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
    this.query = '',
    this.fromDate,
    this.toDate,
    this.billType,
    this.minAmount,
    this.maxAmount,
    this.branch,
    this.year,
    this.sortField = SalesReturnSortField.date,
    this.sortDesc = true,
    this.page = 1,
    this.hasMore = false,
    this.total = 0,
  });

  bool get hasRange => fromDate != null || toDate != null;

  bool get hasAmountRange => minAmount != null || maxAmount != null;

  bool get hasActiveFilters =>
      hasRange ||
      billType != null ||
      hasAmountRange ||
      branch != null ||
      year != null;

  int get activeFilterCount =>
      (hasRange ? 1 : 0) +
      (billType != null ? 1 : 0) +
      (hasAmountRange ? 1 : 0) +
      (branch != null ? 1 : 0) +
      (year != null ? 1 : 0);

  bool get isEmpty => !isLoading && error == null && items.isEmpty;
}

class SalesReturnsListNotifier extends Notifier<SalesReturnsListState> {
  static const int pageSize = 20;
  static const Duration debounce = Duration(milliseconds: 300);

  Timer? _debounceTimer;
  CancelToken? _cancelToken;

  @override
  SalesReturnsListState build() {
    ref.onDispose(() {
      _debounceTimer?.cancel();
      _cancelToken?.cancel();
    });
    return const SalesReturnsListState(isLoading: true);
  }

  SalesRepository get _repo => ref.read(salesRepositoryProvider);

  Future<void> load() async {
    _debounceTimer?.cancel();
    await _fetch(page: 1);
  }

  Future<void> refresh() async {
    state = _copyBase(state, items: const [], error: () => null);
    await load();
  }

  void search(String query) {
    final trimmed = query.trim();
    if (trimmed == state.query) return;
    state = _copyBase(state, query: trimmed);
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, () => _fetch(page: 1));
  }

  Future<void> clearFilters() async {
    _debounceTimer?.cancel();
    state = SalesReturnsListState(
      query: state.query,
      sortField: state.sortField,
      sortDesc: state.sortDesc,
      isLoading: true,
    );
    await _fetch(page: 1);
  }

  void resetTransient({bool reload = false}) {
    _debounceTimer?.cancel();
    _cancelToken?.cancel('screen-exited');
    state = const SalesReturnsListState(isLoading: true);
    if (reload) Future.microtask(load);
  }

  Future<void> applyFilters({
    DateTime? from,
    DateTime? to,
    int? billType,
    double? min,
    double? max,
    int? branch,
    int? year,
  }) async {
    _debounceTimer?.cancel();
    state = SalesReturnsListState(
      query: state.query,
      fromDate: from,
      toDate: to,
      billType: billType,
      minAmount: min,
      maxAmount: max,
      branch: branch,
      year: year,
      sortField: state.sortField,
      sortDesc: state.sortDesc,
      isLoading: true,
    );
    await _fetch(page: 1);
  }

  Future<void> setSortDirection(SalesReturnSortField field, bool desc) async {
    if (field == state.sortField && desc == state.sortDesc) return;
    _debounceTimer?.cancel();
    state = _copyBase(state, sortField: field, sortDesc: desc, loading: true);
    await _fetch(page: 1);
  }

  Future<void> removeFilter(String key) async {
    final s = state;
    await applyFilters(
      from: key == 'date' ? null : s.fromDate,
      to: key == 'date' ? null : s.toDate,
      billType: key == 'billType' ? null : s.billType,
      min: key == 'amount' ? null : s.minAmount,
      max: key == 'amount' ? null : s.maxAmount,
      branch: key == 'branch' ? null : s.branch,
      year: key == 'year' ? null : s.year,
    );
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    await _fetch(page: state.page + 1, append: true);
  }

  String get _fingerprint =>
      '${state.query}|${state.fromDate}|${state.toDate}|${state.billType}|'
      '${state.minAmount}|${state.maxAmount}|${state.branch}|${state.year}|'
      '${state.sortField.key}|${state.sortDesc}';

  Future<void> _fetch({required int page, bool append = false}) async {
    _cancelToken?.cancel();
    final token = CancelToken();
    _cancelToken = token;
    final fingerprint = '$_fingerprint|$page';

    state = append
        ? _copyBase(state, loadingMore: true, error: () => null)
        : _copyBase(state, loading: true, loadingMore: false, error: () => null);

    try {
      final result = await _repo.fetchReturns(
        search: state.query,
        fromDate: state.fromDate,
        toDate: state.toDate,
        billType: state.billType,
        minAmount: state.minAmount,
        maxAmount: state.maxAmount,
        branch: state.branch,
        year: state.year,
        sort: state.sortField,
        sortDesc: state.sortDesc,
        page: page,
        limit: pageSize,
        cancelToken: token,
      );

      if (fingerprint != '$_fingerprint|$page') {
        state = _copyBase(state, loading: false, loadingMore: false);
        return;
      }

      state = SalesReturnsListState(
        items: append ? [...state.items, ...result.items] : result.items,
        query: state.query,
        fromDate: state.fromDate,
        toDate: state.toDate,
        billType: state.billType,
        minAmount: state.minAmount,
        maxAmount: state.maxAmount,
        branch: state.branch,
        year: state.year,
        sortField: state.sortField,
        sortDesc: state.sortDesc,
        page: result.page,
        hasMore: result.hasMore,
        total: result.total,
      );
    } catch (e) {
      if (e is DioException && CancelToken.isCancel(e)) return;
      if (fingerprint != '$_fingerprint|$page') return;
      state = _copyBase(
        state,
        loading: false,
        loadingMore: false,
        error: () => e is SalesException
            ? e.displayMessage
            : 'تعذّر تحميل مردودات المبيعات — أعد المحاولة',
      );
    }
  }

  SalesReturnsListState _copyBase(
    SalesReturnsListState s, {
    List<SalesReturnSummary>? items,
    String? query,
    SalesReturnSortField? sortField,
    bool? sortDesc,
    bool? loading,
    bool? loadingMore,
    String? Function()? error,
  }) {
    return SalesReturnsListState(
      items: items ?? s.items,
      isLoading: loading ?? s.isLoading,
      isLoadingMore: loadingMore ?? s.isLoadingMore,
      error: error != null ? error() : s.error,
      query: query ?? s.query,
      fromDate: s.fromDate,
      toDate: s.toDate,
      billType: s.billType,
      minAmount: s.minAmount,
      maxAmount: s.maxAmount,
      branch: s.branch,
      year: s.year,
      sortField: sortField ?? s.sortField,
      sortDesc: sortDesc ?? s.sortDesc,
      page: s.page,
      hasMore: s.hasMore,
      total: s.total,
    );
  }
}

final salesReturnsListProvider =
    NotifierProvider<SalesReturnsListNotifier, SalesReturnsListState>(
      SalesReturnsListNotifier.new,
    );

final salesReturnFilterOptionsProvider =
    FutureProvider<SalesFilterOptions>((ref) async {
      final token = CancelToken();
      ref.onDispose(token.cancel);
      return ref
          .read(salesRepositoryProvider)
          .fetchReturnFilterOptions(cancelToken: token);
    });

final salesReturnDetailProvider =
    FutureProvider.autoDispose.family<SalesReturnDetail, SalesReturnKey>((
      ref,
      key,
    ) async {
      final token = CancelToken();
      ref.onDispose(token.cancel);
      return ref
          .read(salesRepositoryProvider)
          .fetchReturn(key.returnNo, key.year, cancelToken: token);
    });

// ================================================================
// تقرير المبيعات / the sales report
// ================================================================

/// معايير التقرير — تُبنى من حوار المعطيات ثم تُرسل دفعة واحدة.
/// The report parameters — built by the params dialog, then sent at once.
class SalesReportParams {
  final DateTime? fromDate;
  final DateTime? toDate;
  final List<int> billTypes;
  final List<String> paymentStatuses;
  final double? minAmount;
  final double? maxAmount;
  final List<int> mainGroups;
  final List<int> subGroups;
  final List<int> categories;
  final String periodType;

  const SalesReportParams({
    this.fromDate,
    this.toDate,
    this.billTypes = const [],
    this.paymentStatuses = const [],
    this.minAmount,
    this.maxAmount,
    this.mainGroups = const [],
    this.subGroups = const [],
    this.categories = const [],
    this.periodType = 'monthly',
  });

  SalesReportParams copyWith({
    DateTime? fromDate,
    DateTime? toDate,
    List<int>? billTypes,
    List<String>? paymentStatuses,
    double? minAmount,
    double? maxAmount,
    List<int>? mainGroups,
    List<int>? subGroups,
    List<int>? categories,
    String? periodType,
  }) {
    return SalesReportParams(
      fromDate: fromDate ?? this.fromDate,
      toDate: toDate ?? this.toDate,
      billTypes: billTypes ?? this.billTypes,
      paymentStatuses: paymentStatuses ?? this.paymentStatuses,
      minAmount: minAmount ?? this.minAmount,
      maxAmount: maxAmount ?? this.maxAmount,
      mainGroups: mainGroups ?? this.mainGroups,
      subGroups: subGroups ?? this.subGroups,
      categories: categories ?? this.categories,
      periodType: periodType ?? this.periodType,
    );
  }
}

class SalesReportState {
  final bool isLoading;
  final String? error;
  final SalesReport? report;
  final SalesReportParams? params;

  const SalesReportState({
    this.isLoading = false,
    this.error,
    this.report,
    this.params,
  });
}

/// مدير التقرير: بلا تحميل تلقائي — المستخدم يدخل المعطيات أولاً فيُعرض الحوار عند الفتح.
/// The report manager: nothing loads automatically — the user enters parameters first, so the
/// dialog opens before any request.
class SalesReportNotifier extends Notifier<SalesReportState> {
  CancelToken? _cancelToken;

  @override
  SalesReportState build() {
    ref.onDispose(() => _cancelToken?.cancel());
    return const SalesReportState();
  }

  Future<void> run(SalesReportParams params) async {
    _cancelToken?.cancel();
    final token = CancelToken();
    _cancelToken = token;
    state = SalesReportState(
      isLoading: true,
      report: state.report,
      params: params,
    );

    try {
      final report = await ref.read(salesRepositoryProvider).fetchReport(
        fromDate: params.fromDate,
        toDate: params.toDate,
        billTypes: params.billTypes,
        paymentStatuses: params.paymentStatuses,
        minAmount: params.minAmount,
        maxAmount: params.maxAmount,
        mainGroups: params.mainGroups,
        subGroups: params.subGroups,
        categories: params.categories,
        periodType: params.periodType,
        cancelToken: token,
      );
      state = SalesReportState(report: report, params: params);
    } catch (e) {
      if (e is DioException && CancelToken.isCancel(e)) return;
      state = SalesReportState(
        error: e is SalesException
            ? e.displayMessage
            : 'تعذّر إنشاء التقرير — أعد المحاولة',
        params: params,
      );
    }
  }

  Future<void> changePeriodType(String periodType) async {
    final p = state.params;
    if (p == null || p.periodType == periodType) return;
    final currentReport = state.report;
    if (currentReport != null &&
        currentReport.byPeriods.containsKey(periodType)) {
      state = SalesReportState(
        report: currentReport.withPeriodType(periodType),
        params: p.copyWith(periodType: periodType),
      );
      return;
    }
    await run(p.copyWith(periodType: periodType));
  }

  Future<void> rerun() async {
    final p = state.params;
    if (p != null) await run(p);
  }
}

final salesReportProvider = NotifierProvider<SalesReportNotifier, SalesReportState>(
  SalesReportNotifier.new,
);
