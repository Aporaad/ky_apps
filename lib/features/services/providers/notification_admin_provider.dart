import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/providers/auth_notifier.dart';
import '../data/models/service_notification_model.dart';
import '../data/repositories/notification_admin_repository.dart';

final notificationAdminRepositoryProvider =
    Provider<NotificationAdminRepository>((ref) {
      return NotificationAdminRepository(ref.watch(dioClientProvider));
    });

class NotificationAdminState {
  const NotificationAdminState({
    this.items = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
    this.tab = 'all',
    this.search = '',
    this.eventType = '',
    this.userId,
    this.dateFrom = '',
    this.dateTo = '',
    this.sortBy = 'created_on',
    this.sortDir = 'desc',
    this.currentPage = 1,
    this.lastPage = 1,
    this.total = 0,
    this.selectionMode = false,
    this.selectedIds = const {},
  });

  final List<ServiceNotificationModel> items;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;
  final String tab; // all | sent | pending | failed
  final String search;
  final String eventType;
  final int? userId;
  final String dateFrom;
  final String dateTo;
  final String sortBy;
  final String sortDir;
  final int currentPage;
  final int lastPage;
  final int total;
  final bool selectionMode;
  final Set<int> selectedIds;

  bool get hasMore => currentPage < lastPage;

  NotificationAdminState copyWith({
    List<ServiceNotificationModel>? items,
    bool? isLoading,
    bool? isLoadingMore,
    String? Function()? error,
    String? tab,
    String? search,
    String? eventType,
    int? Function()? userId,
    String? dateFrom,
    String? dateTo,
    String? sortBy,
    String? sortDir,
    int? currentPage,
    int? lastPage,
    int? total,
    bool? selectionMode,
    Set<int>? selectedIds,
  }) {
    return NotificationAdminState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: error != null ? error() : this.error,
      tab: tab ?? this.tab,
      search: search ?? this.search,
      eventType: eventType ?? this.eventType,
      userId: userId != null ? userId() : this.userId,
      dateFrom: dateFrom ?? this.dateFrom,
      dateTo: dateTo ?? this.dateTo,
      sortBy: sortBy ?? this.sortBy,
      sortDir: sortDir ?? this.sortDir,
      currentPage: currentPage ?? this.currentPage,
      lastPage: lastPage ?? this.lastPage,
      total: total ?? this.total,
      selectionMode: selectionMode ?? this.selectionMode,
      selectedIds: selectedIds ?? this.selectedIds,
    );
  }
}

class NotificationAdminNotifier extends Notifier<NotificationAdminState> {
  CancelToken? _cancelToken;
  Timer? _searchDebounce;
  int _requestVersion = 0;

  @override
  NotificationAdminState build() {
    ref.onDispose(() {
      _cancelToken?.cancel();
      _searchDebounce?.cancel();
    });
    Future.microtask(() => load(refresh: true));
    return const NotificationAdminState(isLoading: true);
  }

  NotificationAdminRepository get _repo =>
      ref.read(notificationAdminRepositoryProvider);

  Future<void> load({bool refresh = false}) async {
    _cancelToken?.cancel();
    _cancelToken = CancelToken();
    final version = ++_requestVersion;

    if (refresh) {
      state = state.copyWith(
        isLoading: true,
        error: () => null,
        currentPage: 1,
      );
    }

    try {
      final page = await _repo.fetchNotifications(
        tab: state.tab,
        search: state.search,
        eventType: state.eventType,
        userId: state.userId,
        dateFrom: state.dateFrom,
        dateTo: state.dateTo,
        sortBy: state.sortBy,
        sortDir: state.sortDir,
        page: 1,
        cancelToken: _cancelToken,
      );
      if (version != _requestVersion) return;
      state = state.copyWith(
        items: page.items,
        currentPage: page.currentPage,
        lastPage: page.lastPage,
        total: page.total,
        isLoading: false,
      );
    } catch (e) {
      if (version != _requestVersion) return;
      state = state.copyWith(isLoading: false, error: () => e.toString());
    }
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    state = state.copyWith(isLoadingMore: true);
    try {
      final page = await _repo.fetchNotifications(
        tab: state.tab,
        search: state.search,
        eventType: state.eventType,
        userId: state.userId,
        dateFrom: state.dateFrom,
        dateTo: state.dateTo,
        sortBy: state.sortBy,
        sortDir: state.sortDir,
        page: state.currentPage + 1,
        cancelToken: _cancelToken,
      );
      state = state.copyWith(
        items: [...state.items, ...page.items],
        currentPage: page.currentPage,
        lastPage: page.lastPage,
        total: page.total,
        isLoadingMore: false,
      );
    } catch (_) {
      state = state.copyWith(isLoadingMore: false);
    }
  }

  void setTab(String tab) {
    if (state.tab == tab) return;
    state = state.copyWith(tab: tab, selectedIds: const {});
    load(refresh: true);
  }

  void setSearch(String value) {
    state = state.copyWith(search: value);
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      load(refresh: true);
    });
  }

  void setFilters({
    String? eventType,
    int? Function()? userId,
    String? dateFrom,
    String? dateTo,
    String? sortBy,
    String? sortDir,
  }) {
    state = state.copyWith(
      eventType: eventType ?? state.eventType,
      userId: userId ?? () => state.userId,
      dateFrom: dateFrom ?? state.dateFrom,
      dateTo: dateTo ?? state.dateTo,
      sortBy: sortBy ?? state.sortBy,
      sortDir: sortDir ?? state.sortDir,
    );
    load(refresh: true);
  }

  void toggleSelectionMode() {
    state = state.copyWith(
      selectionMode: !state.selectionMode,
      selectedIds: const {},
    );
  }

  void toggleSelect(int notifId) {
    final next = Set<int>.from(state.selectedIds);
    if (next.contains(notifId)) {
      next.remove(notifId);
    } else {
      next.add(notifId);
    }
    state = state.copyWith(selectedIds: next);
  }

  void selectAll() {
    state = state.copyWith(
      selectedIds: state.items.map((e) => e.notifId).toSet(),
    );
  }

  void clearSelection() {
    state = state.copyWith(selectedIds: const {}, selectionMode: false);
  }
}

final notificationAdminProvider =
    NotifierProvider<NotificationAdminNotifier, NotificationAdminState>(
      NotificationAdminNotifier.new,
    );
