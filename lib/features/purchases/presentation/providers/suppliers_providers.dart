import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/purchase_supplier_models.dart';
import '../../data/repositories/purchases_repository.dart';
import '../../data/repositories/suppliers_repository.dart';

/// مزود مستودع الموردين
/// The suppliers repository provider.
final suppliersRepositoryProvider = Provider<SuppliersRepository>((ref) {
  return SuppliersRepository(client: ref.watch(dioClientProvider));
});

/// حالة قائمة الموردين
/// The supplier list state.
class SuppliersListState {
  const SuppliersListState({
    this.items = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
    this.query = '',
    this.curNo,
    this.balanceState,
    this.activeFrom,
    this.sort = 'name',
    this.sortDesc = false,
    this.page = 1,
    this.pages = 1,
    this.total = 0,
  });

  final List<SupplierModel> items;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;
  final String query;
  final int? curNo;
  final String? balanceState;
  final DateTime? activeFrom;
  final String sort;
  final bool sortDesc;
  final int page;
  final int pages;
  final int total;

  bool get hasMore => page < pages;
  bool get isEmpty => !isLoading && error == null && items.isEmpty;

  SuppliersListState copyWith({
    List<SupplierModel>? items,
    bool? isLoading,
    bool? isLoadingMore,
    String? Function()? error,
    String? query,
    int? Function()? curNo,
    String? Function()? balanceState,
    DateTime? Function()? activeFrom,
    String? sort,
    bool? sortDesc,
    int? page,
    int? pages,
    int? total,
  }) {
    return SuppliersListState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: error != null ? error() : this.error,
      query: query ?? this.query,
      curNo: curNo != null ? curNo() : this.curNo,
      balanceState: balanceState != null ? balanceState() : this.balanceState,
      activeFrom: activeFrom != null ? activeFrom() : this.activeFrom,
      sort: sort ?? this.sort,
      sortDesc: sortDesc ?? this.sortDesc,
      page: page ?? this.page,
      pages: pages ?? this.pages,
      total: total ?? this.total,
    );
  }
}

/// قائمة الموردين — بحث مؤجَّل وإلغاء عند الإهمال
/// The supplier list — debounced search and cancellation on dispose.
class SuppliersListNotifier extends Notifier<SuppliersListState> {
  static const int _limit = 20;

  CancelToken? _cancel;
  Timer? _debounce;
  int _version = 0;

  @override
  SuppliersListState build() {
    ref.onDispose(() {
      _debounce?.cancel();
      _cancel?.cancel();
    });

    Future.microtask(load);

    return const SuppliersListState(isLoading: true);
  }

  Future<void> load() async {
    final version = ++_version;
    _cancel?.cancel();
    _cancel = CancelToken();

    state = state.copyWith(isLoading: true, isLoadingMore: false, error: () => null, page: 1);

    try {
      final page = await ref.read(suppliersRepositoryProvider).fetchSuppliers(
        search: state.query,
        curNo: state.curNo,
        balanceState: state.balanceState,
        activeFrom: state.activeFrom,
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
        error: () => 'تعذّر تحميل الموردين / Failed to load suppliers.',
      );
    }
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;

    final version = _version;
    state = state.copyWith(isLoadingMore: true);

    try {
      final page = await ref.read(suppliersRepositoryProvider).fetchSuppliers(
        search: state.query,
        curNo: state.curNo,
        balanceState: state.balanceState,
        activeFrom: state.activeFrom,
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

  void setCurrency(int? value) {
    state = state.copyWith(curNo: () => value);
    load();
  }

  void setBalanceState(String? value) {
    state = state.copyWith(balanceState: () => value);
    load();
  }

  void setActiveFrom(DateTime? value) {
    state = state.copyWith(activeFrom: () => value);
    load();
  }

  void sortBy(String field) {
    final nextDesc = state.sort == field ? !state.sortDesc : false;
    state = state.copyWith(sort: field, sortDesc: nextDesc);
    load();
  }

  Future<void> refreshNow() => load();
}

final suppliersListProvider =
    NotifierProvider<SuppliersListNotifier, SuppliersListState>(
      SuppliersListNotifier.new,
    );

/// مورد واحد ببطاقته وإحصاءاته
/// One supplier with its card and counters.
final supplierDetailProvider = FutureProvider.autoDispose
    .family<SupplierModel, int>((ref, provNo) async {
      final repo = ref.watch(suppliersRepositoryProvider);
      return repo.fetchSupplier(provNo);
    });

/// كشف حساب المورد — مفتاح مركّب من الرقم والمدى
/// The supplier statement — a key of the number and the period.
class SupplierStatementKey {
  const SupplierStatementKey({required this.provNo, this.fromDate, this.toDate});

  final int provNo;
  final DateTime? fromDate;
  final DateTime? toDate;

  @override
  bool operator ==(Object other) =>
      other is SupplierStatementKey &&
      other.provNo == provNo &&
      other.fromDate == fromDate &&
      other.toDate == toDate;

  @override
  int get hashCode => Object.hash(provNo, fromDate, toDate);
}

final supplierStatementProvider = FutureProvider.autoDispose
    .family<SupplierStatement, SupplierStatementKey>((ref, key) async {
      final repo = ref.watch(suppliersRepositoryProvider);
      return repo.fetchStatement(
        key.provNo,
        fromDate: key.fromDate,
        toDate: key.toDate,
      );
    });

/// خيارات الموردين لمنتقيات النماذج — بحث بمفتاح نصي
/// Supplier options for form pickers — keyed by the search text.
final supplierOptionsProvider = FutureProvider.autoDispose
    .family<List<SupplierOption>, String>((ref, search) async {
      final repo = ref.watch(suppliersRepositoryProvider);
      return repo.fetchOptions(search: search);
    });
