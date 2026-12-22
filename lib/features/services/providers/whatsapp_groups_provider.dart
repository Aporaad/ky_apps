import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/whatsapp_group_model.dart';
import '../data/repositories/service_result.dart';
import '../data/repositories/whatsapp_group_repository.dart';
import 'services_providers.dart';

/// حالة قائمة مجموعات واتساب — تحميل/بيانات/فارغ/خطأ + بحث وترتيب وتصفية
/// WhatsApp-groups list state — loading/data/empty/error plus search, sort, and filter.
class WhatsAppGroupsState {
  final List<WhatsAppGroupModel> groups;
  final int total;
  final bool isLoading;
  final String? error;
  final String query;

  /// null = الكل، true = النشطة فقط، false = المعطّلة فقط
  /// null = all, true = active only, false = inactive only.
  final bool? activeFilter;
  final String sort;
  final String dir;

  const WhatsAppGroupsState({
    this.groups = const [],
    this.total = 0,
    this.isLoading = false,
    this.error,
    this.query = '',
    this.activeFilter,
    this.sort = 'seq',
    this.dir = 'asc',
  });

  WhatsAppGroupsState copyWith({
    List<WhatsAppGroupModel>? groups,
    int? total,
    bool? isLoading,
    String? error,
    bool clearError = false,
    String? query,
    bool? activeFilter,
    bool clearActiveFilter = false,
    String? sort,
    String? dir,
  }) {
    return WhatsAppGroupsState(
      groups: groups ?? this.groups,
      total: total ?? this.total,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : error ?? this.error,
      query: query ?? this.query,
      activeFilter: clearActiveFilter ? null : activeFilter ?? this.activeFilter,
      sort: sort ?? this.sort,
      dir: dir ?? this.dir,
    );
  }
}

/// مُزوِّد مجموعات واتساب — إهالة بحث 300ms وحارس تسابق وإلغاء الطلب عند dispose
/// WhatsApp-groups notifier — 300ms debounce, race guard, and cancellation on dispose.
class WhatsAppGroupsNotifier extends Notifier<WhatsAppGroupsState> {
  Timer? _debounce;
  CancelToken? _cancelToken;
  int _searchVersion = 0;

  WhatsAppGroupRepository get _repo => ref.read(whatsappGroupRepositoryProvider);

  @override
  WhatsAppGroupsState build() {
    ref.onDispose(() {
      _debounce?.cancel();
      _cancelToken?.cancel('disposed');
    });
    Future.microtask(load);
    return const WhatsAppGroupsState(isLoading: true);
  }

  Future<void> load() async {
    _cancelToken?.cancel('superseded');
    _cancelToken = CancelToken();
    final version = ++_searchVersion;

    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final page = await _repo.fetchGroups(
        search: state.query,
        active: state.activeFilter,
        sort: state.sort,
        dir: state.dir,
        cancelToken: _cancelToken,
      );
      if (!ref.mounted) return;
      if (version != _searchVersion) return;
      state = state.copyWith(groups: page.rows, total: page.total, isLoading: false);
    } catch (e) {
      if (!ref.mounted) return;
      if (e is DioException && CancelToken.isCancel(e)) return;
      if (version != _searchVersion) return;
      state = state.copyWith(
        isLoading: false,
        error: 'فشل تحميل المجموعات / Failed to load groups',
      );
    }
  }

  /// بحث بإهالة 300ms
  /// Debounced search (300ms).
  void search(String query) {
    _debounce?.cancel();
    state = state.copyWith(query: query.trim());
    _debounce = Timer(const Duration(milliseconds: 300), load);
  }

  void setActiveFilter(bool? active) {
    if (active == state.activeFilter) return;
    state = state.copyWith(activeFilter: active, clearActiveFilter: active == null);
    load();
  }

  void setSort(String sort) {
    if (sort == state.sort) return;
    state = state.copyWith(sort: sort);
    load();
  }

  void toggleDir() {
    state = state.copyWith(dir: state.dir == 'asc' ? 'desc' : 'asc');
    load();
  }

  Future<ServiceResult> create(Map<String, dynamic> payload) async {
    final result = await _repo.create(payload);
    if (result.success) await load();
    return result;
  }

  Future<ServiceResult> update(int id, Map<String, dynamic> payload) async {
    final result = await _repo.update(id, payload);
    if (result.success) await load();
    return result;
  }

  Future<ServiceResult> delete(int id) async {
    final result = await _repo.delete(id);
    if (result.success) await load();
    return result;
  }

  Future<ServiceResult> toggle(int id) async {
    final result = await _repo.toggle(id);
    if (result.success) await load();
    return result;
  }

  /// تفريغ البحث والتصفية عند مغادرة الشاشة
  /// Clear the search and filter when leaving the screen.
  void resetTransient({bool reload = false}) {
    _debounce?.cancel();
    _cancelToken?.cancel('screen-exited');
    _searchVersion++;
    state = const WhatsAppGroupsState(isLoading: true);
    if (reload) Future.microtask(load);
  }
}

final whatsappGroupsProvider = NotifierProvider<WhatsAppGroupsNotifier, WhatsAppGroupsState>(
  WhatsAppGroupsNotifier.new,
);

/// المجموعات النشطة فقط — لاختيار وجهة الإرسال في شاشة إنشاء الرسالة
/// Active groups only — for the destination picker in the compose screen.
final activeWhatsAppGroupsProvider =
    FutureProvider.autoDispose<List<WhatsAppGroupModel>>((ref) async {
  final page = await ref
      .read(whatsappGroupRepositoryProvider)
      .fetchGroups(active: true, limit: 200);
  return page.rows;
});
