import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/purchase_form_models.dart';
import '../../data/models/purchase_invoice_models.dart';
import '../../data/models/purchase_meta_models.dart';
import '../../data/models/purchase_return_models.dart';
import '../../data/repositories/purchases_repository.dart';

/// مزود مستودع المشتريات — عميل Dio المركزي
/// The purchases repository provider — the shared Dio client.
final purchasesRepositoryProvider = Provider<PurchasesRepository>((ref) {
  return PurchasesRepository(client: ref.watch(dioClientProvider));
});

// ================================================================
// المراجع / references
// ================================================================

/// مراجع النموذج: الأنواع والمخازن والعملات وحسابات الدفع
/// The form reference: types, stores, currencies and cash accounts.
final purchaseReferenceProvider = FutureProvider<PurchaseReference>((ref) async {
  final repo = ref.watch(purchasesRepositoryProvider);
  return repo.fetchReference();
});

/// خيارات فلترة الفواتير
/// The invoice filter facets.
final purchaseInvoiceFiltersProvider = FutureProvider<PurchaseFilterOptions>((
  ref,
) async {
  final repo = ref.watch(purchasesRepositoryProvider);
  return repo.fetchInvoiceFilters();
});

/// خيارات فلترة المردودات
/// The return filter facets.
final purchaseReturnFiltersProvider = FutureProvider<PurchaseFilterOptions>((
  ref,
) async {
  final repo = ref.watch(purchasesRepositoryProvider);
  return repo.fetchReturnFilters();
});

/// حسابات الدفع النقدي
/// The cash and bank accounts.
final purchaseCashAccountsProvider =
    FutureProvider<List<PurchaseCashAccount>>((ref) async {
      final repo = ref.watch(purchasesRepositoryProvider);
      return repo.fetchCashAccounts();
    });

/// بحث الأصناف — عائلة بمفتاح البحث
/// Item search — a family keyed by the search text.
final purchaseItemSearchProvider =
    FutureProvider.autoDispose.family<List<PurchaseItemOption>, String>((
      ref,
      search,
    ) async {
      final repo = ref.watch(purchasesRepositoryProvider);
      return repo.searchItems(search: search);
    });

/// أصناف صنف واحد الفرعية
/// The sub items of one item.
final purchaseSubItemsProvider = FutureProvider.autoDispose
    .family<List<PurchaseSubItemOption>, int>((ref, sanfNo) async {
      final repo = ref.watch(purchasesRepositoryProvider);
      return repo.fetchSubItems(sanfNo);
    });

// ================================================================
// قائمة الفواتير / the invoice list
// ================================================================

/// حالة قائمة فواتير المشتريات — بحث وفلاتر وفرز وتصفح
/// The invoice list state — search, filters, sort and paging.
class PurchaseInvoicesListState {
  const PurchaseInvoicesListState({
    this.items = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
    this.query = '',
    this.fromDate,
    this.toDate,
    this.billType,
    this.provNo,
    this.accNo,
    this.storeNo,
    this.curNo,
    this.year,
    this.branch,
    this.status,
    this.hasReturns,
    this.minAmount,
    this.maxAmount,
    this.sort = 'date',
    this.sortDesc = true,
    this.page = 1,
    this.pages = 1,
    this.total = 0,
  });

  final List<PurchaseInvoiceSummary> items;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;
  final String query;
  final DateTime? fromDate;
  final DateTime? toDate;
  final int? billType;
  final int? provNo;
  final int? accNo;
  final int? storeNo;
  final int? curNo;
  final int? year;
  final int? branch;
  final String? status;
  final String? hasReturns;
  final double? minAmount;
  final double? maxAmount;
  final String sort;
  final bool sortDesc;
  final int page;
  final int pages;
  final int total;

  bool get hasMore => page < pages;
  bool get isEmpty => !isLoading && error == null && items.isEmpty;

  PurchaseInvoicesListState copyWith({
    List<PurchaseInvoiceSummary>? items,
    bool? isLoading,
    bool? isLoadingMore,
    String? Function()? error,
    String? query,
    DateTime? Function()? fromDate,
    DateTime? Function()? toDate,
    int? Function()? billType,
    int? Function()? provNo,
    int? Function()? accNo,
    int? Function()? storeNo,
    int? Function()? curNo,
    int? Function()? year,
    int? Function()? branch,
    String? Function()? status,
    String? Function()? hasReturns,
    double? Function()? minAmount,
    double? Function()? maxAmount,
    String? sort,
    bool? sortDesc,
    int? page,
    int? pages,
    int? total,
  }) {
    return PurchaseInvoicesListState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: error != null ? error() : this.error,
      query: query ?? this.query,
      fromDate: fromDate != null ? fromDate() : this.fromDate,
      toDate: toDate != null ? toDate() : this.toDate,
      billType: billType != null ? billType() : this.billType,
      provNo: provNo != null ? provNo() : this.provNo,
      accNo: accNo != null ? accNo() : this.accNo,
      storeNo: storeNo != null ? storeNo() : this.storeNo,
      curNo: curNo != null ? curNo() : this.curNo,
      year: year != null ? year() : this.year,
      branch: branch != null ? branch() : this.branch,
      status: status != null ? status() : this.status,
      hasReturns: hasReturns != null ? hasReturns() : this.hasReturns,
      minAmount: minAmount != null ? minAmount() : this.minAmount,
      maxAmount: maxAmount != null ? maxAmount() : this.maxAmount,
      sort: sort ?? this.sort,
      sortDesc: sortDesc ?? this.sortDesc,
      page: page ?? this.page,
      pages: pages ?? this.pages,
      total: total ?? this.total,
    );
  }
}

/// قائمة الفواتير: تحميل أولي عبر microtask، بحث مؤجَّل 300ms، وإلغاء عند الإهمال
/// The invoice list: initial load via microtask, 300 ms debounce, cancel on dispose.
class PurchaseInvoicesListNotifier
    extends Notifier<PurchaseInvoicesListState> {
  static const int _limit = 20;

  CancelToken? _cancel;
  Timer? _debounce;
  int _version = 0;

  @override
  PurchaseInvoicesListState build() {
    ref.onDispose(() {
      _debounce?.cancel();
      _cancel?.cancel();
    });

    Future.microtask(load);

    return const PurchaseInvoicesListState(isLoading: true);
  }

  /// تحميل الصفحة الأولى
  /// Load the first page.
  Future<void> load() async {
    final version = ++_version;
    _cancel?.cancel();
    _cancel = CancelToken();

    state = state.copyWith(isLoading: true, isLoadingMore: false, error: () => null, page: 1);

    try {
      final page = await ref.read(purchasesRepositoryProvider).fetchInvoices(
        search: state.query,
        fromDate: state.fromDate,
        toDate: state.toDate,
        billType: state.billType,
        provNo: state.provNo,
        accNo: state.accNo,
        storeNo: state.storeNo,
        curNo: state.curNo,
        year: state.year,
        branch: state.branch,
        status: state.status,
        hasReturns: state.hasReturns,
        minAmount: state.minAmount,
        maxAmount: state.maxAmount,
        sort: state.sort,
        sortDesc: state.sortDesc,
        page: 1,
        limit: _limit,
        cancelToken: _cancel,
      );

      if (version != _version) return;

      state = state.copyWith(
        items: page.items,
        isLoading: false,
        page: page.page,
        pages: page.pages,
        total: page.total,
        error: () => null,
      );
    } on PurchasesException catch (e) {
      if (version != _version) return;
      state = state.copyWith(isLoading: false, error: () => e.displayMessage);
    } catch (_) {
      if (version != _version) return;
      state = state.copyWith(
        isLoading: false,
        error: () => 'تعذّر تحميل فواتير المشتريات / Failed to load purchase invoices.',
      );
    }
  }

  /// تحميل الصفحة التالية
  /// Load the next page.
  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;

    final version = _version;
    state = state.copyWith(isLoadingMore: true);

    try {
      final page = await ref.read(purchasesRepositoryProvider).fetchInvoices(
        search: state.query,
        fromDate: state.fromDate,
        toDate: state.toDate,
        billType: state.billType,
        provNo: state.provNo,
        accNo: state.accNo,
        storeNo: state.storeNo,
        curNo: state.curNo,
        year: state.year,
        branch: state.branch,
        status: state.status,
        hasReturns: state.hasReturns,
        minAmount: state.minAmount,
        maxAmount: state.maxAmount,
        sort: state.sort,
        sortDesc: state.sortDesc,
        page: state.page + 1,
        limit: _limit,
      );

      if (version != _version) return;

      state = state.copyWith(
        items: [...state.items, ...page.items],
        isLoadingMore: false,
        page: page.page,
        pages: page.pages,
        total: page.total,
      );
    } catch (_) {
      if (version != _version) return;
      state = state.copyWith(isLoadingMore: false);
    }
  }

  /// بحث مؤجَّل 300ms — الإدخال السريع لا يطلق طلباً لكل حرف
  /// A 300 ms debounce — fast typing never fires a request per keystroke.
  void search(String value) {
    _debounce?.cancel();
    state = state.copyWith(query: value);

    _debounce = Timer(const Duration(milliseconds: 300), load);
  }

  void setType(int? value) {
    state = state.copyWith(billType: () => value);
    load();
  }

  void setSupplier(int? provNo, {int? accNo}) {
    state = state.copyWith(provNo: () => provNo, accNo: () => accNo);
    load();
  }

  void setStore(int? value) {
    state = state.copyWith(storeNo: () => value);
    load();
  }

  void setCurrency(int? value) {
    state = state.copyWith(curNo: () => value);
    load();
  }

  void setYear(int? value) {
    state = state.copyWith(year: () => value);
    load();
  }

  void setBranch(int? value) {
    state = state.copyWith(branch: () => value);
    load();
  }

  void setStatus(String? value) {
    state = state.copyWith(status: () => value);
    load();
  }

  void setHasReturns(String? value) {
    state = state.copyWith(hasReturns: () => value);
    load();
  }

  void setAmountRange(double? min, double? max) {
    state = state.copyWith(minAmount: () => min, maxAmount: () => max);
    load();
  }

  void setPeriod(DateTime? from, DateTime? to) {
    state = state.copyWith(fromDate: () => from, toDate: () => to);
    load();
  }

  void sortBy(String field, {bool? desc}) {
    final nextDesc = desc ?? (state.sort == field ? !state.sortDesc : true);
    state = state.copyWith(sort: field, sortDesc: nextDesc);
    load();
  }

  void clearFilters() {
    state = state.copyWith(
      billType: () => null,
      provNo: () => null,
      accNo: () => null,
      storeNo: () => null,
      curNo: () => null,
      year: () => null,
      branch: () => null,
      status: () => null,
      hasReturns: () => null,
      minAmount: () => null,
      maxAmount: () => null,
      fromDate: () => null,
      toDate: () => null,
    );
    load();
  }

  Future<void> refreshNow() => load();
}

final purchaseInvoicesListProvider =
    NotifierProvider<PurchaseInvoicesListNotifier, PurchaseInvoicesListState>(
      PurchaseInvoicesListNotifier.new,
    );

/// فاتورة واحدة بالهوية المركّبة
/// One invoice by its composite key.
final purchaseInvoiceDetailProvider = FutureProvider.autoDispose
    .family<PurchaseInvoiceDetail, PurchaseBillKey>((ref, key) async {
      final repo = ref.watch(purchasesRepositoryProvider);
      return repo.fetchInvoice(key.billNo, key.year);
    });

/// السطور القابلة للرد لفاتورة — المفتاح يحمل رقم المردود المستثنى عند التعديل
/// The returnable lines of an invoice — the key carries the excluded return on edit.
class PurchaseReturnableKey {
  const PurchaseReturnableKey({
    required this.billNo,
    required this.year,
    this.excludeReturnNo,
    this.excludeReturnYear,
  });

  final int billNo;
  final int year;
  final int? excludeReturnNo;
  final int? excludeReturnYear;

  @override
  bool operator ==(Object other) =>
      other is PurchaseReturnableKey &&
      other.billNo == billNo &&
      other.year == year &&
      other.excludeReturnNo == excludeReturnNo &&
      other.excludeReturnYear == excludeReturnYear;

  @override
  int get hashCode =>
      Object.hash(billNo, year, excludeReturnNo, excludeReturnYear);
}

final purchaseReturnableProvider = FutureProvider.autoDispose
    .family<PurchaseReturnableInvoice, PurchaseReturnableKey>((ref, key) async {
      final repo = ref.watch(purchasesRepositoryProvider);
      return repo.fetchReturnable(
        key.billNo,
        key.year,
        excludeReturnNo: key.excludeReturnNo,
        excludeReturnYear: key.excludeReturnYear,
      );
    });

// ================================================================
// قائمة المردودات / the return list
// ================================================================

/// حالة قائمة المردودات
/// The return list state.
class PurchaseReturnsListState {
  const PurchaseReturnsListState({
    this.items = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
    this.query = '',
    this.fromDate,
    this.toDate,
    this.billType,
    this.storeNo,
    this.curNo,
    this.year,
    this.sort = 'date',
    this.sortDesc = true,
    this.page = 1,
    this.pages = 1,
    this.total = 0,
  });

  final List<PurchaseReturnSummary> items;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;
  final String query;
  final DateTime? fromDate;
  final DateTime? toDate;
  final int? billType;
  final int? storeNo;
  final int? curNo;
  final int? year;
  final String sort;
  final bool sortDesc;
  final int page;
  final int pages;
  final int total;

  bool get hasMore => page < pages;
  bool get isEmpty => !isLoading && error == null && items.isEmpty;

  PurchaseReturnsListState copyWith({
    List<PurchaseReturnSummary>? items,
    bool? isLoading,
    bool? isLoadingMore,
    String? Function()? error,
    String? query,
    DateTime? Function()? fromDate,
    DateTime? Function()? toDate,
    int? Function()? billType,
    int? Function()? storeNo,
    int? Function()? curNo,
    int? Function()? year,
    String? sort,
    bool? sortDesc,
    int? page,
    int? pages,
    int? total,
  }) {
    return PurchaseReturnsListState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: error != null ? error() : this.error,
      query: query ?? this.query,
      fromDate: fromDate != null ? fromDate() : this.fromDate,
      toDate: toDate != null ? toDate() : this.toDate,
      billType: billType != null ? billType() : this.billType,
      storeNo: storeNo != null ? storeNo() : this.storeNo,
      curNo: curNo != null ? curNo() : this.curNo,
      year: year != null ? year() : this.year,
      sort: sort ?? this.sort,
      sortDesc: sortDesc ?? this.sortDesc,
      page: page ?? this.page,
      pages: pages ?? this.pages,
      total: total ?? this.total,
    );
  }
}

/// قائمة المردودات — نفس نمط الفواتير
/// The return list — same pattern as invoices.
class PurchaseReturnsListNotifier extends Notifier<PurchaseReturnsListState> {
  static const int _limit = 20;

  CancelToken? _cancel;
  Timer? _debounce;
  int _version = 0;

  @override
  PurchaseReturnsListState build() {
    ref.onDispose(() {
      _debounce?.cancel();
      _cancel?.cancel();
    });

    Future.microtask(load);

    return const PurchaseReturnsListState(isLoading: true);
  }

  Future<void> load() async {
    final version = ++_version;
    _cancel?.cancel();
    _cancel = CancelToken();

    state = state.copyWith(isLoading: true, isLoadingMore: false, error: () => null, page: 1);

    try {
      final page = await ref.read(purchasesRepositoryProvider).fetchReturns(
        search: state.query,
        fromDate: state.fromDate,
        toDate: state.toDate,
        billType: state.billType,
        storeNo: state.storeNo,
        curNo: state.curNo,
        year: state.year,
        sort: state.sort,
        sortDesc: state.sortDesc,
        page: 1,
        limit: _limit,
        cancelToken: _cancel,
      );

      if (version != _version) return;

      state = state.copyWith(
        items: page.items,
        isLoading: false,
        page: page.page,
        pages: page.pages,
        total: page.total,
        error: () => null,
      );
    } on PurchasesException catch (e) {
      if (version != _version) return;
      state = state.copyWith(isLoading: false, error: () => e.displayMessage);
    } catch (_) {
      if (version != _version) return;
      state = state.copyWith(
        isLoading: false,
        error: () => 'تعذّر تحميل المردودات / Failed to load purchase returns.',
      );
    }
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;

    final version = _version;
    state = state.copyWith(isLoadingMore: true);

    try {
      final page = await ref.read(purchasesRepositoryProvider).fetchReturns(
        search: state.query,
        fromDate: state.fromDate,
        toDate: state.toDate,
        billType: state.billType,
        storeNo: state.storeNo,
        curNo: state.curNo,
        year: state.year,
        sort: state.sort,
        sortDesc: state.sortDesc,
        page: state.page + 1,
        limit: _limit,
      );

      if (version != _version) return;

      state = state.copyWith(
        items: [...state.items, ...page.items],
        isLoadingMore: false,
        page: page.page,
        pages: page.pages,
        total: page.total,
      );
    } catch (_) {
      if (version != _version) return;
      state = state.copyWith(isLoadingMore: false);
    }
  }

  void search(String value) {
    _debounce?.cancel();
    state = state.copyWith(query: value);
    _debounce = Timer(const Duration(milliseconds: 300), load);
  }

  void setType(int? value) {
    state = state.copyWith(billType: () => value);
    load();
  }

  void setStore(int? value) {
    state = state.copyWith(storeNo: () => value);
    load();
  }

  void setYear(int? value) {
    state = state.copyWith(year: () => value);
    load();
  }

  void setPeriod(DateTime? from, DateTime? to) {
    state = state.copyWith(fromDate: () => from, toDate: () => to);
    load();
  }

  void sortBy(String field) {
    final nextDesc = state.sort == field ? !state.sortDesc : true;
    state = state.copyWith(sort: field, sortDesc: nextDesc);
    load();
  }

  Future<void> refreshNow() => load();
}

final purchaseReturnsListProvider =
    NotifierProvider<PurchaseReturnsListNotifier, PurchaseReturnsListState>(
      PurchaseReturnsListNotifier.new,
    );

/// مردود واحد بالهوية المركّبة
/// One return by its composite key.
final purchaseReturnDetailProvider = FutureProvider.autoDispose
    .family<PurchaseReturnDetail, PurchaseBillKey>((ref, key) async {
      final repo = ref.watch(purchasesRepositoryProvider);
      return repo.fetchReturn(key.billNo, key.year);
    });

// ================================================================
// التقارير / reports
// ================================================================

/// معطيات تقرير المشتريات
/// The purchases report parameters.
class PurchaseReportParams {
  const PurchaseReportParams({
    this.fromDate,
    this.toDate,
    this.type = 'all',
    this.billType,
    this.storeNo,
    this.curNo,
    this.accNo,
    this.status,
    this.minAmount,
    this.maxAmount,
  });

  final DateTime? fromDate;
  final DateTime? toDate;
  final String type;
  final int? billType;
  final int? storeNo;
  final int? curNo;
  final int? accNo;
  final String? status;
  final double? minAmount;
  final double? maxAmount;

  @override
  bool operator ==(Object other) =>
      other is PurchaseReportParams &&
      other.fromDate == fromDate &&
      other.toDate == toDate &&
      other.type == type &&
      other.billType == billType &&
      other.storeNo == storeNo &&
      other.curNo == curNo &&
      other.accNo == accNo &&
      other.status == status &&
      other.minAmount == minAmount &&
      other.maxAmount == maxAmount;

  @override
  int get hashCode => Object.hash(
    fromDate,
    toDate,
    type,
    billType,
    storeNo,
    curNo,
    accNo,
    status,
    minAmount,
    maxAmount,
  );
}

final purchaseReportProvider = FutureProvider.autoDispose
    .family<PurchaseReport, PurchaseReportParams>((ref, params) async {
      final repo = ref.watch(purchasesRepositoryProvider);
      return repo.fetchReport(
        fromDate: params.fromDate,
        toDate: params.toDate,
        type: params.type,
        billType: params.billType,
        storeNo: params.storeNo,
        curNo: params.curNo,
        accNo: params.accNo,
        status: params.status,
        minAmount: params.minAmount,
        maxAmount: params.maxAmount,
      );
    });
