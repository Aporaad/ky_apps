import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/report_model.dart';
import '../../data/repositories/store_reports_repository.dart';

/// مستودع التقارير
/// The reports repository.
final storeReportsRepositoryProvider = Provider<StoreReportsRepository>((ref) {
  return StoreReportsRepository(client: ref.watch(dioClientProvider));
});

// ================================================================
// الأرصدة
// Balances
// ================================================================

/// حالة كشف الأرصدة — معطياته وسطوره وإجمالياته معاً
/// The balance statement's state — its parameters, rows and totals together.
class BalancesState {
  const BalancesState({
    this.filter,
    this.rows = const [],
    this.isLoading = false,
    this.error,
    this.page = 1,
    this.pages = 1,
    this.total = 0,
    this.totalQty = 0,
    this.totalValue = 0,
    this.negative = 0,
    this.hasRun = false,
  });

  /// معطيات آخر تشغيل — الترويسة المطبوعة وشريط المعطيات يقرآن منها
  /// The last run's parameters — the printed header and the meta band read them.
  final BalanceFilter? filter;
  final List<StockBalanceRow> rows;
  final bool isLoading;
  final String? error;
  final int page;
  final int pages;
  final int total;
  final double totalQty;
  final double totalValue;
  final int negative;

  /// هل نُفِّذ كشف واحد على الأقل؟ (يميّز «لم يعرض بعد» عن «لا نتائج»)
  /// Has any statement been run? (distinguishes "not yet" from "no results").
  final bool hasRun;

  /// هل الكشف تاريخي (حتى تاريخ ماضٍ)؟ الترويسة تذكر التاريخ حينئذٍ لا غير
  /// Is the statement historical (up to a past date)? The header names the date then, alone.
  bool get isHistorical => filter?.isHistorical ?? false;

  BalancesState copyWith({
    BalanceFilter? filter,
    List<StockBalanceRow>? rows,
    bool? isLoading,
    String? error,
    int? page,
    int? pages,
    int? total,
    double? totalQty,
    double? totalValue,
    int? negative,
    bool? hasRun,
    bool clearError = false,
    bool clearFilter = false,
  }) {
    return BalancesState(
      filter: clearFilter ? null : filter ?? this.filter,
      rows: rows ?? this.rows,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : error ?? this.error,
      page: page ?? this.page,
      pages: pages ?? this.pages,
      total: total ?? this.total,
      totalQty: totalQty ?? this.totalQty,
      totalValue: totalValue ?? this.totalValue,
      negative: negative ?? this.negative,
      hasRun: hasRun ?? this.hasRun,
    );
  }
}

class BalancesNotifier extends Notifier<BalancesState> {
  CancelToken? _cancelToken;
  int _searchVersion = 0;

  @override
  BalancesState build() {
    ref.onDispose(() => _cancelToken?.cancel());

    // لا جلب عند البناء: الشاشة تفتح نافذة المعطيات بنفسها عند الدخول، وكشفٌ
    // بلا معطيات لا معنى له — السطر الأول يُبنى على اختيار لا على افتراض صامت
    // Nothing fetches on build: the screen opens its own parameters sheet on entry,
    // and a statement without parameters means nothing — the first row is built on
    // a choice, never on a silent assumption.
    return const BalancesState();
  }

  StoreReportsRepository get _repository =>
      ref.read(storeReportsRepositoryProvider);

  /// تشغيل الكشف بمعطيات النافذة المنبثقة — من الصفحة الأولى دائماً
  /// Run the statement with the sheet's parameters — always from the first page.
  Future<void> run(BalanceFilter filter) async {
    _cancelToken?.cancel();
    _cancelToken = CancelToken();
    final version = ++_searchVersion;

    state = state.copyWith(
      filter: filter,
      page: 1,
      isLoading: true,
      clearError: true,
    );

    await _fetch(version, 1);
  }

  /// بحث سريع داخل المعطيات الحالية — يُدمج في المعطيات ويُشغّل من جديد
  /// A quick search inside the current parameters — merged in and run afresh.
  Future<void> search(String value) async {
    final filter = (state.filter ?? const BalanceFilter()).copyWith(
      search: value.trim(),
    );

    return run(filter);
  }

  Future<void> goToPage(int page) async {
    if (state.filter == null) return;

    _cancelToken?.cancel();
    _cancelToken = CancelToken();
    final version = ++_searchVersion;

    state = state.copyWith(page: page, isLoading: true, clearError: true);

    await _fetch(version, page);
  }

  /// الجلب المشترك: حرس الإصدار يمنع سباق طلبين، وحرس الإلغاء يمنع ظهور
  /// إلغاءٍ مقصود كخطأ
  /// The shared fetch: the version guard stops two requests racing, and the
  /// cancel guard keeps an intentional cancellation from surfacing as an error.
  Future<void> _fetch(int version, int page) async {
    final filter = state.filter;

    if (filter == null) return;

    try {
      final result = await _repository.fetchBalances(
        filter: filter,
        page: page,
        cancelToken: _cancelToken,
      );

      if (!ref.mounted || version != _searchVersion) return;

      state = state.copyWith(
        rows: result.rows,
        isLoading: false,
        page: page,
        pages: result.meta['pages'] is num
            ? (result.meta['pages'] as num).toInt()
            : 1,
        total: result.totalRows,
        totalQty: result.meta['qty'] is num
            ? (result.meta['qty'] as num).toDouble()
            : 0,
        totalValue: result.meta['value'] is num
            ? (result.meta['value'] as num).toDouble()
            : 0,
        negative: result.meta['negative'] is num
            ? (result.meta['negative'] as num).toInt()
            : 0,
        hasRun: true,
      );
    } catch (error) {
      if (error is DioException && CancelToken.isCancel(error)) return;
      if (!ref.mounted || version != _searchVersion) return;

      state = state.copyWith(isLoading: false, error: storeErrorMessage(error));
    }
  }

  /// تسجيل طباعة/تصدير الكشف
  /// Log the statement's print/export event.
  Future<void> logExport(String action) async {
    await _repository.logAction(
      path: '/stores/reports/export-log',
      action: action,
      extra: {'report': 'balances'},
    );
  }

  /// تفريغ المعطيات والنتائج عند مغادرة الشاشة — لا جلب تلقائي، والمعطيات
  /// نفسها هي القرار الذي يعيده المستخدم من النافذة عند العودة
  /// Clears the parameters and rows when the screen exits — no auto fetch; the
  /// parameters are the decision the user re-takes in the sheet on return.
  ///
  /// `reload` مقصود به اتساق التوقيع مع بقية المزودات؛ كشف بلا معطيات
  /// لا معنى له أصلاً فلا يُعاد جلبه.
  /// `reload` is kept only to align the signature with every other notifier;
  /// an unparameterised statement has nothing to refetch.
  void resetTransient({bool reload = false}) {
    _searchVersion++;
    _cancelToken?.cancel('screen-exited');
    state = const BalancesState();
  }
}

final balancesProvider = NotifierProvider<BalancesNotifier, BalancesState>(
  BalancesNotifier.new,
);

// ================================================================
// تقرير الحركة والخلاصة
// Movement and summary report
// ================================================================

class StoreReportState {
  const StoreReportState({
    this.filter,
    this.isLoading = false,
    this.error,
    this.movementRows = const [],
    this.summaryRows = const [],
    this.totalIn = 0,
    this.totalOut = 0,
    this.totalValue = 0,
    this.stats = const ReportStats(),
    this.sections = const [],
    this.truncated = false,
    this.hasRun = false,
  });

  /// المعطيات المستخدمة في آخر تشغيل — ترويسة الطباعة تقرأ منها
  /// The parameters of the last run — the printed header reads them.
  final StoreReportFilter? filter;
  final bool isLoading;
  final String? error;
  final List<StockMovementRow> movementRows;
  final List<StockSummaryRow> summaryRows;
  final double totalIn;
  final double totalOut;
  final double totalValue;

  /// الإحصاءات الكاملة للتقرير: السابق والوارد والمنصرف والصافي والحالي كمية وقيمة
  /// The report's full statistics: opening, in, out, net and closing, quantity and value.
  final ReportStats stats;

  /// أقسام التقرير الموسّع — عنوان وإحصاء لكل قسم بترتيبه
  /// The sections of a scoped report — a label and statistics per section, in order.
  final List<ReportSectionHeader> sections;
  final bool truncated;

  /// هل نُفِّذ تقرير واحد على الأقل؟ (يميّز «لم يعرض بعد» عن «لا نتائج»)
  /// Has any report been run? (distinguishes "not yet" from "no results").
  final bool hasRun;

  StoreReportKind get kind => filter?.kind ?? StoreReportKind.movement;

  bool get isEmpty =>
      hasRun && movementRows.isEmpty && summaryRows.isEmpty && !isLoading;

  StoreReportState copyWith({
    StoreReportFilter? filter,
    bool? isLoading,
    String? error,
    List<StockMovementRow>? movementRows,
    List<StockSummaryRow>? summaryRows,
    double? totalIn,
    double? totalOut,
    double? totalValue,
    ReportStats? stats,
    List<ReportSectionHeader>? sections,
    bool? truncated,
    bool? hasRun,
    bool clearError = false,
  }) {
    return StoreReportState(
      filter: filter ?? this.filter,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : error ?? this.error,
      movementRows: movementRows ?? this.movementRows,
      summaryRows: summaryRows ?? this.summaryRows,
      totalIn: totalIn ?? this.totalIn,
      totalOut: totalOut ?? this.totalOut,
      totalValue: totalValue ?? this.totalValue,
      stats: stats ?? this.stats,
      sections: sections ?? this.sections,
      truncated: truncated ?? this.truncated,
      hasRun: hasRun ?? this.hasRun,
    );
  }
}

/// عنوان قسم وإحصاؤه — يقرّرهما الخادم لا الشاشة
/// A section's label and statistics — decided by the server, not the screen.
class ReportSectionHeader {
  const ReportSectionHeader({
    required this.key,
    required this.label,
    required this.stats,
  });

  /// مفتاح القسم كما يحمله كل سطر في `sectionKey` — به تُقرن الإحصاءات بالسطور
  /// The section key as every row carries it in `sectionKey` — the pair used to join the
  /// statistics to their rows.
  final String key;
  final String label;
  final ReportStats stats;
}

class StoreReportNotifier extends Notifier<StoreReportState> {
  CancelToken? _cancelToken;
  int _requestVersion = 0;

  @override
  StoreReportState build() {
    ref.onDispose(() => _cancelToken?.cancel());

    return const StoreReportState();
  }

  StoreReportsRepository get _repository =>
      ref.read(storeReportsRepositoryProvider);

  /// تشغيل التقرير بمعطيات النافذة المنبثقة
  /// Run the report with the filter sheet's parameters.
  Future<void> run(StoreReportFilter filter) async {
    // Cancellation can resolve as an empty response; only this run owns state.
    // Invalidate the previous run even if the replacement has invalid dates.
    final version = ++_requestVersion;
    _cancelToken?.cancel();
    _cancelToken = null;

    if (!filter.isValid) {
      state = state.copyWith(
        filter: filter,
        isLoading: false,
        error: 'تاريخ البداية بعد تاريخ النهاية',
      );

      return;
    }

    _cancelToken = CancelToken();

    state = state.copyWith(
      filter: filter,
      isLoading: true,
      clearError: true,
      movementRows: const [],
      summaryRows: const [],
    );

    try {
      if (filter.kind == StoreReportKind.movement) {
        final result = await _repository.fetchMovement(
          filter,
          cancelToken: _cancelToken,
        );

        if (!ref.mounted || version != _requestVersion) return;

        state = StoreReportState(
          filter: filter,
          isLoading: false,
          hasRun: true,
          movementRows: result.rows,
          totalIn: result.totalIn,
          totalOut: result.totalOut,
          totalValue: result.totalValue,
          stats: result.stats,
          sections: [
            for (var i = 0; i < result.sectionLabels.length; i++)
              ReportSectionHeader(
                key: i < result.sectionKeys.length ? result.sectionKeys[i] : '',
                label: result.sectionLabels[i],
                stats: result.sectionStats[i],
              ),
          ],
          truncated: result.truncated,
        );

        return;
      }

      final result = await _repository.fetchSummary(
        filter,
        cancelToken: _cancelToken,
      );

      if (!ref.mounted || version != _requestVersion) return;

      state = StoreReportState(
        filter: filter,
        isLoading: false,
        hasRun: true,
        summaryRows: result.rows,
        totalIn: result.totalIn,
        totalOut: result.totalOut,
        totalValue: result.totalValue,
        stats: result.stats,
        truncated: result.truncated,
      );
    } catch (error) {
      if (error is DioException && CancelToken.isCancel(error)) return;
      if (!ref.mounted || version != _requestVersion) return;

      state = state.copyWith(
        isLoading: false,
        hasRun: true,
        error: storeErrorMessage(error),
      );
    }
  }

  /// تحديث المعطيات دون تشغيل (تعديل النافذة)
  /// Update the parameters without running (while editing the sheet).
  void updateFilter(StoreReportFilter filter) =>
      state = state.copyWith(filter: filter);

  /// تسجيل طباعة/تصدير التقرير
  /// Log the report print/export event.
  Future<void> logExport(String action) async {
    final filter = state.filter;

    await _repository.logAction(
      path: '/stores/reports/export-log',
      action: action,
      extra: {
        'report': filter?.kind.code ?? 'movement',
        'from': filter?.fromText ?? '',
        'to': filter?.toText ?? '',
      },
    );
  }

  /// تفريغ معطيات التقرير والنتائج عند مغادرة الشاشة.
  /// Clears the parameters and the rows when the report screen exits.
  ///
  /// لا `reload`: تقرير بلا معطيات لا يُنفَّذ، والمعطيات نفسها هي القرار
  /// الذي على المستخدم اتخاذه من النافذة المنبثقة عند العودة.
  /// No `reload` — a report without parameters cannot run, and the parameters
  /// themselves are the decision the user must re-take in the sheet on return.
  void resetTransient({bool reload = false}) {
    // `reload` مقصود به اتساق التوقيع مع بقية المزودات؛ تقرير بلا معطيات
    // لا معنى له أصلاً فلا يُعاد جلبه.
    // `reload` is kept only to align the signature with every other notifier;
    // an unparameterised report has nothing to refetch.
    _requestVersion++;
    _cancelToken?.cancel('screen-exited');
    _cancelToken = null;
    state = const StoreReportState();
  }
}

final storeReportProvider = NotifierProvider<StoreReportNotifier, StoreReportState>(
  StoreReportNotifier.new,
);
