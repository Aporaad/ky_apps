import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/cutting_bill_detail_model.dart';
import '../../data/models/cutting_bill_filter_options_model.dart';
import '../../data/models/cutting_bill_summary_model.dart';
import '../../data/models/cutting_movement_model.dart';
import '../../data/models/tailoring_create_models.dart';
import '../../data/models/tailoring_edit_models.dart';
import '../../data/models/tailoring_reference_model.dart';
import '../../data/repositories/tailoring_repository.dart';
import 'tailoring_create_providers.dart';

// ================================================================
// المستودع
// ================================================================

/// مزود مستودع التفصيل — عميل Dio المركزي
/// The tailoring repository provider — the shared Dio client.
final tailoringRepositoryProvider = Provider<TailoringRepository>((ref) {
  return TailoringRepository(client: ref.watch(dioClientProvider));
});

// ================================================================
// قائمة الفواتير
// ================================================================

/// حالة قائمة فواتير التفصيل: بحث، فلاتر موسّعة، فرز، وتصفح لانهائي
/// The cutting-bill list state: search, extended filters, sort and infinite paging.
class CuttingBillsListState {
  final List<CuttingBillSummary> items;
  final bool isLoading;

  /// تحميل صفحة تالية مع بقاء الصفوف المعروضة
  /// Loading the next page while the shown rows stay in place.
  final bool isLoadingMore;
  final String? error;
  final String query;
  final DateTime? fromDate;
  final DateTime? toDate;

  /// نوع الفاتورة (كود رقمي) — `null` يعني الكل
  /// The bill kind (numeric code) — `null` means all.
  final int? billKind;

  /// حالة التسليم: `pending` / `delivered` — `null` يعني الكل
  /// Delivery state: `pending` / `delivered` — `null` means all.
  final String? delivery;

  /// مرحلة السير الحالية (ORDSID) — `null` يعني الكل
  /// The current workflow stage (ORDSID) — `null` means all.
  final int? stage;

  /// حالة الدفع: `paid` / `partial` / `unpaid` — تُعرض فقط مع صلاحية الدفع
  /// Payment state: `paid` / `partial` / `unpaid` — offered only with the payment grant.
  final String? payment;

  /// الاستعجال: `true` مستعجلة فقط، `false` غير المستعجلة، `null` الكل
  /// Urgency: `true` urgent only, `false` non-urgent, `null` all.
  final bool? urgent;

  /// رقم الفرع — `null` يعني الكل / the branch number — `null` means all
  final int? branch;

  /// سنة الفاتورة — `null` يعني الكل / the bill year — `null` means all
  final int? year;

  /// حقل الفرز الحالي — الافتراضي التاريخ / the current sort field — date by default
  final CuttingBillSortField sortField;

  /// اتجاه الفرز: تنازلي افتراضياً / sort direction: descending by default
  final bool sortDesc;

  final int page;
  final bool hasMore;
  final int total;

  const CuttingBillsListState({
    this.items = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
    this.query = '',
    this.fromDate,
    this.toDate,
    this.billKind = 1,
    this.delivery,
    this.stage,
    this.payment,
    this.urgent,
    this.branch,
    this.year,
    this.sortField = CuttingBillSortField.date,
    this.sortDesc = true,
    this.page = 1,
    this.hasMore = false,
    this.total = 0,
  });

  /// هل الفلتر الزمني مطبَّق؟ — يُستخدم لإظهار شريحة النطاق
  /// Is a date range applied? — drives the range chip.
  bool get hasRange => fromDate != null || toDate != null;

  /// هل أي فلتر (غير البحث) مطبَّق؟ — يقود شارة زر الفلترة وحالة الفراغ
  /// Is any filter (besides search) applied? — drives the filter badge and empty state.
  bool get hasActiveFilters =>
      hasRange ||
      billKind != null ||
      delivery != null ||
      stage != null ||
      payment != null ||
      urgent != null ||
      branch != null ||
      year != null;

  /// عدد الفلاتر النشطة — يظهر على زر الفلترة
  /// The number of active filters — shown on the filter button.
  int get activeFilterCount =>
      (hasRange ? 1 : 0) +
      (billKind != null ? 1 : 0) +
      (delivery != null ? 1 : 0) +
      (stage != null ? 1 : 0) +
      (payment != null ? 1 : 0) +
      (urgent != null ? 1 : 0) +
      (branch != null ? 1 : 0) +
      (year != null ? 1 : 0);

  /// حالة فراغ بلا خطأ وبلا تحميل
  /// An empty state with no error and no loading.
  bool get isEmpty => !isLoading && error == null && items.isEmpty;

  CuttingBillsListState copyWith({
    List<CuttingBillSummary>? items,
    bool? isLoading,
    bool? isLoadingMore,
    String? error,
    String? query,
    DateTime? fromDate,
    DateTime? toDate,
    CuttingBillSortField? sortField,
    bool? sortDesc,
    int? page,
    bool? hasMore,
    int? total,
    bool clearError = false,
    bool clearRange = false,
  }) {
    return CuttingBillsListState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: clearError ? null : error ?? this.error,
      query: query ?? this.query,
      fromDate: clearRange ? null : fromDate ?? this.fromDate,
      toDate: clearRange ? null : toDate ?? this.toDate,
      billKind: billKind,
      delivery: delivery,
      stage: stage,
      payment: payment,
      urgent: urgent,
      branch: branch,
      year: year,
      sortField: sortField ?? this.sortField,
      sortDesc: sortDesc ?? this.sortDesc,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      total: total ?? this.total,
    );
  }
}

/// إدارة قائمة الفواتير: تحميل أول، بحث مؤجَّل، فلاتر موسّعة، فرز، وتحميل المزيد
/// The bill list manager: first load, debounced search, extended filters, sort and load-more.
class CuttingBillsListNotifier extends Notifier<CuttingBillsListState> {
  /// حجم الصفحة — 20 توازن بين زمن الاستجابة على أوراكل وطول القائمة
  /// The page size — 20 balances the Oracle response time against list length.
  static const int pageSize = 20;

  /// تأخير البحث — 300ms كما في بقية شاشات البحث بالتطبيق
  /// The search debounce — 300ms, matching the app's other search screens.
  static const Duration debounce = Duration(milliseconds: 300);

  Timer? _debounceTimer;
  CancelToken? _cancelToken;

  @override
  CuttingBillsListState build() {
    // لا طلب داخل build: الشاشة تطلب التحميل الأول في `initState` مرة واحدة. الطلب هنا كان
    // يُطلق طلباً ثانياً يُلغي الأول (`_cancelToken.cancel()`) فيظهر خطأ عابر ثم تُعرض القائمة.
    // No request inside build: the screen asks for the first load once in `initState`. A request
    // here fired a second one that cancelled the first, which flashed an error then showed the list.
    ref.onDispose(() {
      _debounceTimer?.cancel();
      _cancelToken?.cancel();
    });

    return const CuttingBillsListState(isLoading: true);
  }

  TailoringRepository get _repo => ref.read(tailoringRepositoryProvider);

  /// تحميل الصفحة الأولى بمعايير الحالة الحالية
  /// Load the first page with the state's current criteria.
  Future<void> load() async {
    _debounceTimer?.cancel();
    await _fetch(page: 1);
  }

  /// إعادة التحميل من الصفر مع إفراغ القائمة — زر التحديث
  /// Reload from scratch, clearing the list — the refresh action.
  Future<void> refresh() async {
    state = state.copyWith(items: const [], clearError: true);
    await load();
  }

  /// بحث مؤجَّل: كل ضغطة مفتاح تُلغي المؤقّت السابق
  /// Debounced search: each keystroke cancels the previous timer.
  void search(String query) {
    final trimmed = query.trim();
    if (trimmed == state.query) return;

    state = state.copyWith(query: trimmed);
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, () => _fetch(page: 1));
  }

  /// مسح البحث والفلاتر معاً — الفرز الحالي يبقى كما هو
  /// Clear the search and every filter together — the current sort stays.
  Future<void> clearFilters() async {
    _debounceTimer?.cancel();
    state = CuttingBillsListState(
      sortField: state.sortField,
      sortDesc: state.sortDesc,
      isLoading: true,
    );
    await _fetch(page: 1);
  }

  /// تفريغ البحث والنطاق الزمني عند مغادرة قسم التفصيل أو نهاية الجلسة.
  /// Clears the search and the date range when the tailoring section exits.
  ///
  /// `reload` — الشاشة في `IndexedStack` لا تفك عند التبديل، فلا يُعاد
  ///    `initState`؛ الجلب هنا يعيد القائمة كاملة بدل نتائج آخر بحث.
  /// `reload` — the portal keeps the screen mounted across tab switches, so
  ///    `initState` never reruns; a refetch here is what swaps the last search
  ///    results back for the full list.
  void resetTransient({bool reload = false}) {
    _debounceTimer?.cancel();
    if (_cancelToken != null && !_cancelToken!.isCancelled) {
      _cancelToken!.cancel('screen-exited');
    }
    _cancelToken = null;
    state = const CuttingBillsListState(isLoading: true);
    if (reload) Future.microtask(load);
  }

  /// تطبيق نطاق زمني (أحدهما قد يكون `null`) مع بقاء بقية الفلاتر والبحث
  /// Apply a date range (either end may be `null`) keeping the other filters and search.
  Future<void> setRange(DateTime? from, DateTime? to) async {
    await applyFilters(
      from: from,
      to: to,
      billKind: state.billKind,
      delivery: state.delivery,
      stage: state.stage,
      payment: state.payment,
      urgent: state.urgent,
      branch: state.branch,
      year: state.year,
    );
  }

  /// تغيير تصنيف الفاتورة من الشريط العلوي وإعادة التحميل.
  /// Change bill kind from the top bar and reload.
  Future<void> setBillKind(int? kind) async {
    await applyFilters(
      from: state.fromDate,
      to: state.toDate,
      billKind: kind,
      delivery: state.delivery,
      stage: state.stage,
      payment: state.payment,
      urgent: state.urgent,
      branch: state.branch,
      year: state.year,
    );
  }

  /// إزالة فلتر واحد باسمه مع بقاء بقية الفلاتر والبحث والفرز — تُستخدم من شرائح
  /// الفلاتر النشطة فوق القائمة.
  /// Remove one filter by name keeping the other filters, the search and the sort —
  /// used by the active-filter chips above the list.
  Future<void> removeFilter(String key) async {
    final s = state;
    await applyFilters(
      from: key == 'date' ? null : s.fromDate,
      to: key == 'date' ? null : s.toDate,
      billKind: key == 'billKind' ? null : s.billKind,
      delivery: key == 'delivery' ? null : s.delivery,
      stage: key == 'stage' ? null : s.stage,
      payment: key == 'payment' ? null : s.payment,
      urgent: key == 'urgent' ? null : s.urgent,
      branch: key == 'branch' ? null : s.branch,
      year: key == 'year' ? null : s.year,
    );
  }

  /// تطبيق كل الفلاتر دفعة واحدة (من لوحة الفلترة) ثم إعادة التحميل.
  /// كل قيمة `null` تعني «الكل» — اللوحة تُرسل صورتها كاملة لا فرقاً جزئياً.
  /// Apply every filter at once (from the filter sheet), then reload.
  /// A `null` value means "all" — the sheet sends its whole picture, not a partial diff.
  Future<void> applyFilters({
    DateTime? from,
    DateTime? to,
    int? billKind,
    String? delivery,
    int? stage,
    String? payment,
    bool? urgent,
    int? branch,
    int? year,
  }) async {
    _debounceTimer?.cancel();
    state = CuttingBillsListState(
      query: state.query,
      fromDate: from,
      toDate: to,
      billKind: billKind,
      delivery: delivery,
      stage: stage,
      payment: payment,
      urgent: urgent,
      branch: branch,
      year: year,
      sortField: state.sortField,
      sortDesc: state.sortDesc,
      isLoading: true,
    );
    await _fetch(page: 1);
  }

  /// اختيار حقل فرز: الحقل نفسه يعكس الاتجاه، وحقل جديد يبدأ بالتصاعدي
  /// (إلا التاريخ فيبدأ تنازلياً — الأحدث أولاً هو عرف القسم).
  /// Pick a sort field: the same field flips the direction; a new field starts ascending
  /// (except date, which starts descending — newest first is the section's convention).
  Future<void> setSort(CuttingBillSortField field) async {
    final desc =
        field == state.sortField
            ? !state.sortDesc
            : field == CuttingBillSortField.date;
    await setSortDirection(field, desc);
  }

  /// ضبط اتجاه الفرز صراحة ثم إعادة التحميل من الصفحة الأولى
  /// Set the sort direction explicitly, then reload from the first page.
  Future<void> setSortDirection(CuttingBillSortField field, bool desc) async {
    if (field == state.sortField && desc == state.sortDesc) return;
    _debounceTimer?.cancel();
    state = state.copyWith(sortField: field, sortDesc: desc, isLoading: true);
    await _fetch(page: 1);
  }

  /// تحميل الصفحة التالية وإلحاقها بالقائمة
  /// Load the next page and append it.
  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    await _fetch(page: state.page + 1, append: true);
  }

  /// بصمة المعايير: تغيّر أي معيار بعد الإرسال يُلغي قبول الرد
  /// The criteria fingerprint: any criterion changing after sending invalidates the reply.
  String get _criteriaFingerprint =>
      '${state.query}|${state.fromDate}|${state.toDate}|${state.billKind}|'
      '${state.delivery}|${state.stage}|${state.payment}|${state.urgent}|'
      '${state.branch}|${state.year}|${state.sortField.key}|${state.sortDesc}';

  /// نقطة جلب الصفحة القابلة للاستبدال — تستخدمها قائمة التعديل من الجداول الأساسية.
  /// The replaceable page fetch — the edit list overrides it with base-table reads.
  Future<CuttingBillPage> fetchPage({
    required String search,
    required DateTime? fromDate,
    required DateTime? toDate,
    required int? billKind,
    required String? delivery,
    required int? stage,
    required String? payment,
    required bool? urgent,
    required int? branch,
    required int? year,
    required CuttingBillSortField sort,
    required bool sortDesc,
    required int page,
    required int limit,
    required CancelToken cancelToken,
  }) {
    return _repo.fetchBills(
      search: search,
      fromDate: fromDate,
      toDate: toDate,
      billKind: billKind,
      delivery: delivery,
      stage: stage,
      payment: payment,
      urgent: urgent,
      branch: branch,
      year: year,
      sort: sort,
      sortDesc: sortDesc,
      page: page,
      limit: limit,
      cancelToken: cancelToken,
    );
  }

  /// الجلب الفعلي — نسخة الاستعلام تُحرس كي لا تطمس نتيجة قديمة نتيجة أحدث
  /// The actual fetch — the query version is guarded so a stale result never
  /// overwrites a newer one.
  Future<void> _fetch({required int page, bool append = false}) async {
    if (_cancelToken != null && !_cancelToken!.isCancelled) {
      _cancelToken!.cancel();
    }
    final token = CancelToken();
    _cancelToken = token;

    // بصمة الطلب: تغيّر أي معيار بعد الإرسال يُلغي قبول الرد
    // The request fingerprint: any criterion changing after sending invalidates the reply.
    final fingerprint = '$_criteriaFingerprint|$page';

    state =
        append
            ? state.copyWith(isLoadingMore: true, clearError: true)
            : state.copyWith(
              isLoading: true,
              isLoadingMore: false,
              clearError: true,
            );

    try {
      final result = await fetchPage(
        search: state.query,
        fromDate: state.fromDate,
        toDate: state.toDate,
        billKind: state.billKind,
        delivery: state.delivery,
        stage: state.stage,
        payment: state.payment,
        urgent: state.urgent,
        branch: state.branch,
        year: state.year,
        sort: state.sortField,
        sortDesc: state.sortDesc,
        page: page,
        limit: pageSize,
        cancelToken: token,
      );

      if (fingerprint != '$_criteriaFingerprint|$page') {
        // طلب تجاوزه أحدث: يُطفأ مؤشر التحميل كي لا تعلق الشاشة على الدوران
        // A newer request superseded this one: the loading flag is cleared so the screen never
        // stays on the spinner.
        state = state.copyWith(isLoading: false, isLoadingMore: false);
        return;
      }

      state = state.copyWith(
        items: append ? [...state.items, ...result.items] : result.items,
        isLoading: false,
        isLoadingMore: false,
        page: result.page,
        hasMore: result.hasMore,
        total: result.total,
        clearError: true,
      );
    } catch (e) {
      if (e is DioException && CancelToken.isCancel(e)) return;
      if (fingerprint != '$_criteriaFingerprint|$page') {
        return;
      }

      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        error:
            e is TailoringException
                ? e.displayMessage
                : 'تعذّر تحميل فواتير التفصيل — أعد المحاولة',
      );
    }
  }
}

final cuttingBillsListProvider =
    NotifierProvider<CuttingBillsListNotifier, CuttingBillsListState>(
      CuttingBillsListNotifier.new,
    );

/// قائمة تعديل مستقلة — تقرأ الجداول الأساسية وتحفظ قدرة التعديل لكل فاتورة.
/// Independent edit list — base-table reads preserve each invoice's edit capability.
class TailoringEditListNotifier extends CuttingBillsListNotifier {
  @override
  Future<CuttingBillPage> fetchPage({
    required String search,
    required DateTime? fromDate,
    required DateTime? toDate,
    required int? billKind,
    required String? delivery,
    required int? stage,
    required String? payment,
    required bool? urgent,
    required int? branch,
    required int? year,
    required CuttingBillSortField sort,
    required bool sortDesc,
    required int page,
    required int limit,
    required CancelToken cancelToken,
  }) async {
    try {
      final result = await ref
          .read(tailoringCreateRepositoryProvider)
          .fetchEditBills(
            search: search,
            fromDate: fromDate,
            toDate: toDate,
            billKind: billKind,
            delivery: delivery,
            stage: stage,
            payment: payment,
            urgent: urgent,
            branch: branch,
            year: year,
            sort: sort.key,
            sortDesc: sortDesc,
            page: page,
            limit: limit,
            cancelToken: cancelToken,
          );

      return CuttingBillPage(
        items: result.items.map(_toSummary).toList(),
        total: result.total,
        page: result.page,
        pages: result.pages,
        limit: result.limit,
      );
    } on TailoringCreateException catch (e) {
      throw TailoringException(e.displayMessage);
    }
  }

  CuttingBillSummary _toSummary(TailoringEditListItem item) {
    return CuttingBillSummary(
      billNo: item.billNo,
      year: item.year,
      manualBillNo: item.manualBillNo,
      date: item.date,
      rawDate: DateTime.tryParse(item.date ?? ''),
      custNo: item.custNo,
      custName: item.custName ?? '',
      telNo1: item.telNo1,
      urgent: item.urgent,
      modelsCount: item.modelsCount,
      piecesCount: item.piecesCount,
      total: item.total,
      net: item.total,
      paid: item.paid,
      remaining: item.remaining,
      paymentStatus:
          item.paid <= 0
              ? CuttingPaymentStatus.unpaid
              : item.paid >= item.total
              ? CuttingPaymentStatus.paid
              : CuttingPaymentStatus.partial,
      ordsdid: item.stage,
      billKind: item.billKind,
      branchNo: item.branchNo,
      editMode: item.capability.mode,
      financialEditable: item.capability.financialEditable,
      editReasons: item.capability.reasons,
    );
  }
}

final tailoringEditBillsListProvider =
    NotifierProvider<TailoringEditListNotifier, CuttingBillsListState>(
      TailoringEditListNotifier.new,
    );

/// خيارات فلترة القائمة (facets): الأنواع والسنوات والفروع من الخادم.
/// The list filter options (facets): kinds, years and branches from the server.
///
/// لا `autoDispose`: القيم شبه ثابتة ويستفيد منها كل فتح للوحة الفلترة.
/// Not `autoDispose`: the values are near-static and every filter-sheet open reuses them.
final cuttingBillFilterOptionsProvider =
    FutureProvider<CuttingBillFilterOptions>((ref) async {
      final token = CancelToken();
      ref.onDispose(token.cancel);

      return ref
          .read(tailoringRepositoryProvider)
          .fetchBillFilterOptions(cancelToken: token);
    });

// ================================================================
// تفصيل فاتورة واحدة
// ================================================================

/// تفصيل فاتورة بالهوية المركّبة (رقم، سنة)
/// One bill's detail by the composite identity (number, year).
///
/// `autoDispose` لأن الشاشة تحجز نسخة واحدة ثم تُغلق؛ ولا داعي لإبقاء الفواتير مفتوحة.
/// `autoDispose` because the screen holds one detail then closes; bills need not stay cached.
final cuttingBillDetailProvider = FutureProvider.autoDispose
    .family<CuttingBillDetail, CuttingBillKey>((ref, key) async {
      final token = CancelToken();
      ref.onDispose(token.cancel);

      return ref
          .read(tailoringRepositoryProvider)
          .fetchBill(key.billNo, key.year, cancelToken: token);
    });

// ================================================================
// سجل حركة الموديل المختار
// ================================================================

/// مفتاح طلب سجل الحركة: الفاتورة + أرقام طلبات أقمشة الموديل المختار
/// The movement request key: the bill plus the selected model's fabric order ids.
class CuttingMovementsKey {
  final int billNo;
  final int year;
  final List<int> ohdIds;

  const CuttingMovementsKey({
    required this.billNo,
    required this.year,
    required this.ohdIds,
  });

  /// «رقم/سنة:طلب» — شكل ثابت يُستخدم لمقارنة المفاتيح
  /// A stable shape used to compare keys.
  String get id => '$billNo/$year:${ohdIds.join(",")}';

  @override
  bool operator ==(Object other) =>
      other is CuttingMovementsKey && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => id;
}

/// سجل حركة أقمشة الموديل المختار — يُحمَّل فقط عند فتح قسم الحركة
/// The selected model's fabric movement log — loaded only when its section opens.
final cuttingMovementsProvider = FutureProvider.autoDispose
    .family<List<CuttingMovement>, CuttingMovementsKey>((ref, key) async {
      if (key.ohdIds.isEmpty) return const [];

      final token = CancelToken();
      ref.onDispose(token.cancel);

      return ref
          .read(tailoringRepositoryProvider)
          .fetchMovements(key.billNo, key.year, key.ohdIds, cancelToken: token);
    });

// ================================================================
// المرجعيات
// ================================================================

/// تسميات المقاسات + الأنواع + الأشكال + الحالات — مشتركة بين الشاشات
/// Measurement labels, types, shapes and stages — shared across the screens.
///
/// لا `autoDispose`: المرجعيات شبه ثابتة ويستفيد منها كل فتح لاحق.
/// Not `autoDispose`: the reference data is near-static and every later open reuses it.
final tailoringReferenceProvider = FutureProvider<TailoringReference>((
  ref,
) async {
  final token = CancelToken();
  ref.onDispose(token.cancel);

  return ref
      .read(tailoringRepositoryProvider)
      .fetchReference(cancelToken: token);
});
