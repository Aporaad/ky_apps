import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/tailor_models.dart';
import '../../data/repositories/tailor_line_repository.dart';

/// المستودع — يُعاد بناؤه عند تغيّر الجلسة كما في بقية الأقسام
/// The repository — rebuilt on session change, like the other sections.
final tailorLineRepositoryProvider = Provider<TailorLineRepository>((ref) {
  ref.watch(
    authNotifierProvider.select(
      (auth) => (auth.isAuthenticated, auth.user?.id),
    ),
  );

  return TailorLineRepository(client: ref.watch(dioClientProvider));
});

/// عدادات المحطات الثلاث
/// The three station counters.
final tailorSummaryProvider =
    FutureProvider.autoDispose<TailorSummary>((ref) async {
      final token = CancelToken();
      ref.onDispose(() => token.cancel('production-summary-disposed'));

      return ref
          .read(tailorLineRepositoryProvider)
          .fetchSummary(cancelToken: token);
    });

/// العاملون في محطة (خياطون الآن، وخياطون في المرحلة التالية)
/// The workers of a station (tailors now, tailors in the next phase).
final tailorWorkersProvider =
    FutureProvider.autoDispose.family<List<TailorWorker>, String>((
      ref,
      section,
    ) async {
      final token = CancelToken();
      ref.onDispose(() => token.cancel('production-workers-disposed'));

      return ref
          .read(tailorLineRepositoryProvider)
          .fetchWorkers(section, cancelToken: token);
    });

/// مفتاح قائمة المحطة: القسم + العامل + تبويب الاعتماد
/// The station-list key: section + worker + approval tab.
class TailorListArgs {
  final String section;
  final int? workerNo;
  final String kind;
  final String status;
  final String classification;
  final String sort;

  const TailorListArgs({
    required this.section,
    this.workerNo,
    this.kind = 'active',
    this.status = 'unapproved',
    this.classification = 'all',
    this.sort = 'asc',
  });

  @override
  bool operator ==(Object other) =>
      other is TailorListArgs &&
      other.section == section &&
      other.workerNo == workerNo &&
      other.kind == kind &&
      other.status == status &&
      other.classification == classification &&
      other.sort == sort;

  @override
  int get hashCode =>
      Object.hash(section, workerNo, kind, status, classification, sort);
}

class TailorListState {
  final List<TailorInvoice> items;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;
  final String search;
  final int page;
  final int total;
  final bool hasMore;

  const TailorListState({
    this.items = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
    this.search = '',
    this.page = 0,
    this.total = 0,
    this.hasMore = false,
  });

  bool get isEmpty => !isLoading && error == null && items.isEmpty;

  TailorListState copyWith({
    List<TailorInvoice>? items,
    bool? isLoading,
    bool? isLoadingMore,
    String? Function()? error,
    String? search,
    int? page,
    int? total,
    bool? hasMore,
  }) {
    return TailorListState(
      items: items == null ? this.items : List.unmodifiable(items),
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: error == null ? this.error : error(),
      search: search ?? this.search,
      page: page ?? this.page,
      total: total ?? this.total,
      hasMore: hasMore ?? this.hasMore,
    );
  }
}

/// قائمة المحطة: بحث مؤجّل 300ms، إلغاء الطلب السابق، وتصفح كسول
/// The station list: 300ms debounced search, cancellation, lazy paging.
class TailorListNotifier extends Notifier<TailorListState> {
  final TailorListArgs args;

  TailorListNotifier(this.args);

  Timer? _debounce;
  CancelToken? _cancelToken;
  int _searchVersion = 0;

  static const pageSize = 20;

  @override
  TailorListState build() {
    ref.watch(tailorLineRepositoryProvider);
    ref.onDispose(_cancelWork);
    Future.microtask(() {
      if (ref.mounted) load();
    });

    return const TailorListState(isLoading: true);
  }

  Future<void> load() async {
    _debounce?.cancel();
    await _fetch(1, append: false);
  }

  Future<void> refresh() => load();

  void search(String value) {
    final query = value.trim();
    if (query == state.search) return;

    _cancelWork();
    state = TailorListState(search: query, isLoading: true);
    _debounce = Timer(const Duration(milliseconds: 300), load);
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    await _fetch(state.page + 1, append: true);
  }

  /// إزالة فواتير عولجت للتو من القائمة دون انتظار إعادة الجلب
  /// Drop just-processed invoices from the list without waiting for a refetch.
  void removeInvoices(Set<int> ohids) {
    final remaining = state.items.where((item) => !ohids.contains(item.ohid)).toList();

    state = state.copyWith(
      items: remaining,
      total: state.total - (state.items.length - remaining.length),
    );
  }

  Future<void> _fetch(int page, {required bool append}) async {
    _cancelToken?.cancel('production-request-replaced');
    final token = _cancelToken = CancelToken();
    final version = ++_searchVersion;
    final searchAtRequest = state.search;

    state = state.copyWith(
      isLoading: !append,
      isLoadingMore: append,
      error: () => null,
    );

    try {
      final result = await ref
          .read(tailorLineRepositoryProvider)
          .fetchInvoices(
            args.section,
            search: searchAtRequest,
            workerNo: args.workerNo,
            kind: args.kind,
            status: args.status,
            classification: args.classification,
            sort: args.sort,
            page: page,
            limit: pageSize,
            cancelToken: token,
          );

      if (!ref.mounted || token.isCancelled || version != _searchVersion) return;

      final merged = <int, TailorInvoice>{
        if (append)
          for (final item in state.items) item.ohid: item,
        for (final item in result.items) item.ohid: item,
      };

      state = state.copyWith(
        items: merged.values.toList(),
        isLoading: false,
        isLoadingMore: false,
        page: result.page,
        total: result.total,
        hasMore: result.page < result.pages,
      );
    } on DioException catch (error) {
      if (CancelToken.isCancel(error) || !ref.mounted || version != _searchVersion) {
        return;
      }

      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        error: () => error.message ?? 'تعذر تحميل القائمة',
      );
    } on TailorApiException catch (error) {
      if (!ref.mounted || version != _searchVersion) return;

      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        error: () => error.message,
      );
    } catch (error) {
      if (!ref.mounted || version != _searchVersion) return;

      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        error: () => 'تعذر تحميل القائمة: $error',
      );
    }
  }

  void _cancelWork() {
    _searchVersion++;
    _debounce?.cancel();
    _cancelToken?.cancel('production-list-disposed');
  }
}

final tailorListProvider = NotifierProvider.autoDispose.family<
  TailorListNotifier,
  TailorListState,
  TailorListArgs
>(TailorListNotifier.new);

/// مفتاح قطع فاتورة واحدة
/// The pieces key for one invoice.
class TailorPiecesArgs {
  final String section;
  final int ohid;
  final int? workerNo;

  const TailorPiecesArgs({
    required this.section,
    required this.ohid,
    this.workerNo,
  });

  @override
  bool operator ==(Object other) =>
      other is TailorPiecesArgs &&
      other.section == section &&
      other.ohid == ohid &&
      other.workerNo == workerNo;

  @override
  int get hashCode => Object.hash(section, ohid, workerNo);
}

final tailorPiecesProvider =
    FutureProvider.autoDispose.family<List<TailorPiece>, TailorPiecesArgs>((
      ref,
      args,
    ) async {
      final token = CancelToken();
      ref.onDispose(() => token.cancel('production-pieces-disposed'));

      return ref
          .read(tailorLineRepositoryProvider)
          .fetchPieces(
            args.section,
            args.ohid,
            workerNo: args.workerNo,
            cancelToken: token,
          );
    });

/// حالة الكتابة — تُراقَب من الشاشة كي لا تُفرَّغ قبل اكتمال الحفظ
/// The write state — watched by the screen so it is not disposed mid-save.
class TailorMutations extends Notifier<AsyncValue<TailorActionResult?>> {
  @override
  AsyncValue<TailorActionResult?> build() => const AsyncValue.data(null);

  Future<TailorActionResult?> run(
    Future<TailorActionResult> Function() action,
  ) async {
    state = const AsyncValue.loading();

    try {
      final result = await action();
      state = AsyncValue.data(result);
      return result;
    } catch (error, stack) {
      state = AsyncValue.error(error, stack);
      return null;
    }
  }
}

final tailorMutationsProvider =
    NotifierProvider.autoDispose<
      TailorMutations,
      AsyncValue<TailorActionResult?>
    >(TailorMutations.new);
