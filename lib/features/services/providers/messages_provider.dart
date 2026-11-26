import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/message_filter.dart';
import '../data/models/message_model.dart';
import '../data/models/message_page.dart';
import '../data/repositories/message_repository.dart';
import '../data/repositories/service_result.dart';
import 'services_providers.dart';

/// قناة الرسائل — تُحدد المستودع والمسار
/// Message channel — selects which repository/base path to use.
enum MessageChannel { sms, whatsapp }

/// حالة سجل الرسائل — صفحة + فلتر + تحديد متعدد + عمليات جارية
/// Message-log state — a page, a filter, multi-selection, and in-flight operations.
class MessagesState {
  final MessagePage page;
  final MessageFilter filter;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;

  /// المعرّفات المحددة في وضع التحديد المتعدد
  final Set<int> selected;

  /// هل وضع التحديد المتعدد مفعّل؟ (يُفعّل بزر «تحديد» ولو بلا اختيار)
  /// Is multi-selection mode on? (entered via the "select" button even with nothing chosen)
  final bool selectionMode;

  /// المعرّفات التي يجري عليها إجراء الآن (تُعطَّل أيقوناتها)
  final Set<int> busy;

  const MessagesState({
    this.page = const MessagePage(),
    this.filter = const MessageFilter(),
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
    this.selected = const {},
    this.selectionMode = false,
    this.busy = const {},
  });

  List<MessageModel> get rows => page.rows;

  bool get hasMore => page.hasMore;

  int countOf(String status) => page.countOf(status);

  MessagesState copyWith({
    MessagePage? page,
    MessageFilter? filter,
    bool? isLoading,
    bool? isLoadingMore,
    String? error,
    bool clearError = false,
    Set<int>? selected,
    bool? selectionMode,
    Set<int>? busy,
  }) {
    return MessagesState(
      page: page ?? this.page,
      filter: filter ?? this.filter,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: clearError ? null : error ?? this.error,
      selected: selected ?? this.selected,
      selectionMode: selectionMode ?? this.selectionMode,
      busy: busy ?? this.busy,
    );
  }
}

/// مُزوِّد سجل الرسائل لكل قناة — إهالة البحث وحارس التسابق وإلغاء الطلب عند dispose
/// Per-channel message-log notifier — debounce, race guard, and cancellation on dispose.
class MessagesNotifier extends Notifier<MessagesState> {
  MessagesNotifier(this.channel);

  final MessageChannel channel;

  static const _pageSize = 50;

  Timer? _debounce;
  CancelToken? _cancelToken;
  int _searchVersion = 0;

  MessageRepository get _repo => channel == MessageChannel.sms
      ? ref.read(smsRepositoryProvider)
      : ref.read(whatsappRepositoryProvider);

  @override
  MessagesState build() {
    ref.onDispose(() {
      _debounce?.cancel();
      _cancelToken?.cancel('disposed');
    });
    Future.microtask(load);
    return const MessagesState(isLoading: true);
  }

  /// تحميل الصفحة الأولى بالفلتر الحالي — يُلغي الطلب السابق لمنع التسابق
  /// Load page one under the current filter — cancels the in-flight request.
  Future<void> load() async {
    _cancelToken?.cancel('superseded');
    _cancelToken = CancelToken();
    final version = ++_searchVersion;

    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final page = await _repo.fetchPage(
        state.filter,
        page: 1,
        limit: _pageSize,
        cancelToken: _cancelToken,
      );
      // المزوّد قد يُصفّى أثناء انتظار الشبكة (مغادرة القسم/انتهاء الجلسة)
      // The provider may be disposed while the network call is in flight.
      if (!ref.mounted) return;
      if (version != _searchVersion) return;
      state = state.copyWith(page: page, isLoading: false, selected: const {});
    } catch (e) {
      if (!ref.mounted) return;
      if (e is DioException && CancelToken.isCancel(e)) return;
      if (version != _searchVersion) return;
      state = state.copyWith(
        isLoading: false,
        error: 'فشل تحميل السجل / Failed to load messages',
      );
    }
  }

  /// تحميل الصفحة التالية وإلحاقها بالحالية
  /// Load the next page and append it.
  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.page.hasMore) return;

    state = state.copyWith(isLoadingMore: true);
    final next = state.page.page + 1;

    try {
      final page = await _repo.fetchPage(state.filter, page: next, limit: _pageSize);
      if (!ref.mounted) return;
      state = state.copyWith(
        page: MessagePage(
          rows: [...state.page.rows, ...page.rows],
          total: page.total,
          page: page.page,
          limit: page.limit,
          pages: page.pages,
          counts: page.counts,
        ),
        isLoadingMore: false,
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(isLoadingMore: false);
    }
  }

  void setStatus(String status) {
    if (status == state.filter.status) return;
    state = state.copyWith(filter: state.filter.copyWith(status: status));
    load();
  }

  void setSource(String source) {
    if (source == state.filter.source) return;
    state = state.copyWith(filter: state.filter.copyWith(source: source));
    load();
  }

  /// بحث بإهالة 300ms
  /// Debounced search (300ms).
  void search(String query) {
    _debounce?.cancel();
    state = state.copyWith(filter: state.filter.copyWith(search: query));
    _debounce = Timer(const Duration(milliseconds: 300), load);
  }

  /// تطبيق فلتر كامل من نافذة الفلاتر
  /// Apply a complete filter from the filter sheet.
  ///
  /// `acrossAllTabs` — بعد تطبيق تصفية جديدة نعرض نتائجها من **كل التبويبات** (الحالة = الكل)،
  /// فيظهر أثرها فوراً على كل الحالات لا على التبويبة التي فُتحت منها النافذة؛ ثم يستطيع المستخدم
  /// النزول إلى تبويبة بعينها والتصفية تبقى مطبَّقة عليها.
  /// After a *new* filter the results are shown across every status, so its effect is visible on all
  /// tabs at once; narrowing to a tab afterwards keeps the filter applied.
  void applyFilter(MessageFilter filter, {bool acrossAllTabs = false}) {
    final next = acrossAllTabs ? filter.copyWith(status: 'all') : filter;
    if (next == state.filter) return;
    state = state.copyWith(filter: next);
    load();
  }

  void refresh() => load();

  // ── التحديد المتعدد / multi-selection ───────────────────────────────────────

  void toggleSelection(int id) {
    final selected = Set<int>.from(state.selected);
    if (!selected.remove(id)) selected.add(id);
    state = state.copyWith(selected: selected, selectionMode: true);
  }

  void enterSelectionMode() => state = state.copyWith(selectionMode: true);

  void exitSelectionMode() => state = state.copyWith(selectionMode: false, selected: const {});

  void selectAllOnPage() {
    state = state.copyWith(
      selected: state.rows.map((r) => r.id).toSet(),
      selectionMode: true,
    );
  }

  void clearSelection() => state = state.copyWith(selected: const {});

  /// هل كل صفوف الصفحة محددة؟
  /// Is every row on the page selected?
  bool get allOnPageSelected =>
      state.rows.isNotEmpty && state.selected.length >= state.rows.length;

  // ── الإجراءات / actions ─────────────────────────────────────────────────────

  Future<ServiceResult> updateMessage(int id, Map<String, dynamic> payload) {
    return _run(id, () => _repo.update(id, payload));
  }

  Future<ServiceResult> deleteMessage(int id) {
    return _run(id, () => _repo.delete(id));
  }

  Future<ServiceResult> pauseMessage(int id) {
    return _run(id, () => _repo.pause(id));
  }

  Future<ServiceResult> resumeMessage(int id) {
    return _run(id, () => _repo.resume(id));
  }

  Future<ServiceResult> sendNow(int id) {
    return _run(id, () => _repo.sendNow(id));
  }

  Future<ServiceResult> resend(int id) {
    return _run(id, () => _repo.resend(id));
  }

  Future<ServiceResult> bulkResend(List<int> ids) => _runBulk('resend', ids);

  Future<ServiceResult> bulkPause(List<int> ids) => _runBulk('pause', ids);

  Future<ServiceResult> bulkDelete(List<int> ids) => _runBulk('delete', ids);

  /// إعادة المحاولة بعد نجاح عملية كتابة
  /// Refresh after a successful write.
  void resetTransient({bool reload = false}) {
    _debounce?.cancel();
    _cancelToken?.cancel('screen-exited');
    _searchVersion++;
    state = state.copyWith(
      isLoading: true,
      isLoadingMore: false,
      // مغادرة الشاشة تُصفّر التصفية كلها (بحث/حالة/فلترة) — نفس سلوك بقية أقسام المشروع
      // Leaving the screen clears the whole filter (search/status/advanced), like the other sections.
      filter: const MessageFilter(),
      selected: const {},
      selectionMode: false,
      busy: const {},
      clearError: true,
    );
    if (reload) Future.microtask(load);
  }

  Future<ServiceResult> _run(int id, Future<ServiceResult> Function() action) async {
    state = state.copyWith(busy: {...state.busy, id});
    try {
      final result = await action();
      if (result.success) await load();
      return result;
    } finally {
      if (ref.mounted) {
        final busy = Set<int>.from(state.busy)..remove(id);
        state = state.copyWith(busy: busy);
      }
    }
  }

  Future<ServiceResult> _runBulk(String action, List<int> ids) async {
    if (ids.isEmpty) {
      return const ServiceResult(success: false, message: 'لم تحدد أي رسالة');
    }

    state = state.copyWith(busy: ids.toSet());
    try {
      final result = await _repo.bulk(action, ids);
      await load();
      return result;
    } finally {
      if (ref.mounted) {
        state = state.copyWith(busy: const {}, selected: const {}, selectionMode: false);
      }
    }
  }
}

final messagesProvider = NotifierProvider.family<MessagesNotifier, MessagesState, MessageChannel>(
  MessagesNotifier.new,
);
