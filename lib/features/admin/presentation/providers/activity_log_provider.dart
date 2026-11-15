import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/user_activity_model.dart';
import '../../data/repositories/admin_user_repository.dart';
import 'admin_users_provider.dart';

/// حالة سجل النشاط العام — البحث والفلترة المتقدمة على مستوى الخادم
/// The general audit-trail state: search and advanced filtering, all resolved server-side.
class ActivityLogState {
  final List<UserActivityModel> rows;
  final ActivityFilters filters;
  final ActivityFilterOptions options;
  final String search;
  final bool isLoading;
  final bool isLoadingMore;
  final bool isLoadingOptions;
  final String? error;
  final int page;
  final int limit;
  final int total;
  final int pages;

  const ActivityLogState({
    this.rows = const [],
    this.filters = const ActivityFilters(),
    this.options = const ActivityFilterOptions(),
    this.search = '',
    this.isLoading = false,
    this.isLoadingMore = false,
    this.isLoadingOptions = false,
    this.error,
    this.page = 1,
    this.limit = 50,
    this.total = 0,
    this.pages = 0,
  });

  bool get hasMore => page < pages;

  /// كم فلترًا فعّالًا إلى جانب البحث — يظهّر الرقم على زر الفلترة
  /// Active filters alongside search — the badge on the filter button.
  int get activeFilterCount => filters.activeCount;

  ActivityLogState copyWith({
    List<UserActivityModel>? rows,
    ActivityFilters? filters,
    ActivityFilterOptions? options,
    String? search,
    bool? isLoading,
    bool? isLoadingMore,
    bool? isLoadingOptions,
    String? error,
    int? page,
    int? limit,
    int? total,
    int? pages,
    bool clearError = false,
  }) {
    return ActivityLogState(
      rows: rows ?? this.rows,
      filters: filters ?? this.filters,
      options: options ?? this.options,
      search: search ?? this.search,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isLoadingOptions: isLoadingOptions ?? this.isLoadingOptions,
      error: clearError ? null : error ?? this.error,
      page: page ?? this.page,
      limit: limit ?? this.limit,
      total: total ?? this.total,
      pages: pages ?? this.pages,
    );
  }
}

/// محمّل سجل النشاط العام بخيارات الفلترة والبحث
/// Loads the general trail with its filter options and debounced search.
///
/// الفلترة كلها تُرسل للخادم: صفحة واحدة مقطوعة محلياً كانت ستكذب على العدّاد وتجعل «تحميل
/// المزيد» يعيد تصفية ما هو محمّل فقط. وبحثُ النص يُثبَّط 300ms كبقية الشاشات.
/// Every filter goes to the server: a locally sliced page would fake the totals and make "load
/// more" re-filter only what was already in memory. Text search is debounced 300 ms like elsewhere.
class ActivityLogNotifier extends Notifier<ActivityLogState> {
  CancelToken? _cancelToken;
  int _requestVersion = 0;
  Timer? _debounce;

  @override
  ActivityLogState build() {
    ref.onDispose(() {
      _debounce?.cancel();
      _cancelToken?.cancel('provider-disposed');
    });

    // الخادم مصدر القيم، فلا قائمة ثابتة في العميل تتباعد مع الجدول
    // Options come from the server so the client list cannot drift from the table.
    Future.microtask(() {
      loadOptions();
      load();
    });

    return const ActivityLogState();
  }

  AdminUserRepository get _repo => ref.read(adminUserRepositoryProvider);

  /// قيم الفلاتر المتاحة — تُحمَّل مرة واحدة وتُحدَّث عند الحاجة
  /// The available filter values — fetched once, refreshed on demand.
  Future<void> loadOptions() async {
    state = state.copyWith(isLoadingOptions: true);
    final token = CancelToken();
    try {
      final options = await _repo.fetchFilterOptions(cancelToken: token);
      state = state.copyWith(options: options, isLoadingOptions: false);
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) return;
      // قائمة فلاتر فاشلة لا تُسقط الشاشة: تبقى الحقول النصية متاحة بلا قوائم
      // A failed options fetch must not blank the screen; free-text fields still work.
      state = state.copyWith(isLoadingOptions: false);
    }
  }

  /// الصفحة الأولى بالشروط الحالية — تُستدعى عند كل تغيير فلتر أو بحث
  /// First page under the current criteria — called on every filter or search change.
  Future<void> load() async {
    final version = ++_requestVersion;
    _cancelToken?.cancel('superseded');
    final token = CancelToken();
    _cancelToken = token;

    state = state.copyWith(isLoading: true, page: 1, clearError: true);

    try {
      final result = await _repo.fetchTrail(
        filters: state.filters,
        page: 1,
        limit: state.limit,
        cancelToken: token,
      );
      if (version != _requestVersion) return;

      state = state.copyWith(
        rows: result.items,
        total: result.total,
        pages: result.pages,
        page: result.page,
        isLoading: false,
        clearError: true,
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) return;
      if (version != _requestVersion) return;
      state = state.copyWith(
        isLoading: false,
        error: 'تعذّر تحميل السجل: ${e.message ?? e.type.name}',
      );
    } catch (e) {
      if (version != _requestVersion) return;
      state = state.copyWith(isLoading: false, error: 'تعذّر تحميل السجل: $e');
    }
  }

  /// الصفحات التالية — تُلحق بلا إعادة بناء القائمة
  /// Next pages — appended without rebuilding the list.
  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;

    final version = _requestVersion;
    final token = CancelToken();
    _cancelToken = token;
    state = state.copyWith(isLoadingMore: true);

    try {
      final result = await _repo.fetchTrail(
        filters: state.filters,
        page: state.page + 1,
        limit: state.limit,
        cancelToken: token,
      );
      if (version != _requestVersion) return;

      state = state.copyWith(
        rows: [...state.rows, ...result.items],
        page: result.page,
        total: result.total,
        pages: result.pages,
        isLoadingMore: false,
        clearError: true,
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) return;
      state = state.copyWith(
        isLoadingMore: false,
        error: 'تعذّر تحميل المزيد: ${e.message ?? e.type.name}',
      );
    } catch (e) {
      state = state.copyWith(isLoadingMore: false, error: 'تعذّر تحميل المزيد: $e');
    }
  }

  /// الكتابة تُثبَّط ثم تُعيد التحميل؛ المعرّف يبقى كما كتبه المستخدم ليراه في الحقل فوراً
  /// Typing is debounced before reloading; the text stays in state so the field never flickers.
  void search(String text) {
    state = state.copyWith(search: text, filters: state.filters.copyWith(search: text));
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), load);
  }

  /// تطبيق مجموعة فلاتر جديدة من ورقة الفلترة ثم إعادة التحميل
  /// Apply a fresh filter set from the sheet, then reload.
  void applyFilters(ActivityFilters filters) {
    _debounce?.cancel();
    // البحث يعيش في الحقل؛ عند بناء الفلاتر من الورقة نحمله كي لا يضيع عند تغيير فلتر آخر
    // Search lives in the text field; rebuild the set carrying it so it survives a filter change.
    state = state.copyWith(filters: filters.copyWith(search: state.search));
    load();
  }

  /// فتح نظيف: يمسح فلاتر وبحث زيارة سابقة ثم يحمّل. عند تمرير مستخدم يُثبَّط السجل عليه.
  /// A clean open: wipes the previous visit's filters/search, then loads. With a user id, the
  /// trail is pinned to that user. Without one, it starts on the whole log.
  ///
  /// السبب أن نفس المزود يخدم الآن مدخلي اللوحة العامة وبطاقة المستخدم؛ بلا تصفير كان فلتر
  /// المستخدم من بطاقة سابقة يتسرّب إلى السجل العام.
  void openFresh({String? userId}) {
    _debounce?.cancel();
    state = state.copyWith(
      filters: ActivityFilters(user: userId),
      search: '',
      rows: const [],
      page: 1,
      clearError: true,
    );
    load();
  }

  /// تغيير الحالة بسرعة من شرائط فوق القائمة (ناجحة/فاشلة/الكل)
  /// Quick status change from the chips above the list (success/failed/all).
  void setStatus(String? status) {
    final filters = status == null
        ? state.filters.copyWith(clearStatus: true)
        : state.filters.copyWith(status: status);
    state = state.copyWith(filters: filters);
    load();
  }

  /// تثبيت الفلتر على مستخدم بعينه من الشريط العلوي
  /// Pin the trail to one user from the top bar.
  void setUser(String? userId) {
    final filters = (userId == null || userId.isEmpty)
        ? state.filters.copyWith(clearUser: true)
        : state.filters.copyWith(user: userId);
    state = state.copyWith(filters: filters);
    load();
  }

  /// إزالة كل الفلاتر مع إبقاء النص الحالي في حقل البحث
  /// Drop every filter while keeping the search field's current text.
  void clearFilters() {
    _debounce?.cancel();
    state = state.copyWith(filters: ActivityFilters(search: state.search));
    load();
  }

  /// مسح البحث والفلترة معاً والعودة للسجل الكامل
  /// Clear both search and filters, returning to the whole log.
  void resetAll() {
    _debounce?.cancel();
    state = state.copyWith(search: '', filters: const ActivityFilters());
    load();
  }
}

final activityLogProvider = NotifierProvider<ActivityLogNotifier, ActivityLogState>(
  ActivityLogNotifier.new,
);
