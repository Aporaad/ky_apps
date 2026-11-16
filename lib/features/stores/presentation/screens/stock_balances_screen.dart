import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/widgets/report_a4_sheet.dart';
import '../../../../core/widgets/report_letterhead_branding.dart';
import '../../../../core/widgets/report_signature_footer.dart';
import '../../../../core/widgets/report_zoom_view.dart';
import '../../../app_config/presentation/providers/app_config_notifier.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/report_model.dart';
import '../../data/models/store_reference.dart';
import '../providers/reports_providers.dart';
import '../providers/stores_providers.dart';
import '../utils/report_columns.dart';
import '../utils/report_totals.dart';
import '../utils/store_export.dart';
import '../widgets/balance_filter_sheet.dart';
import '../widgets/report_columns_sheet.dart';
import '../widgets/report_data_table.dart';
import '../widgets/report_stats_band.dart';
import '../widgets/store_ui.dart';

/// أرصدة المخازن — كشف رسمي بمعطيات تُختار في نافذة منبثقة عند الدخول
/// Store balances — an official statement whose parameters are chosen in a sheet on entry.
///
/// ── الرصيد هنا هو نفسه الذي يقرأه أمر الصرف عند التحقق من الكفاية، فلا يمكن أن تظهر
///    كمية «متاحة» في الشاشة ويُرفض الصرف بسببها.
/// ── The balance here is the same one the issue order checks against, so the screen can
///    never show a quantity the server then refuses.
///
/// ── النافذة تُفتح تلقائياً عند الدخول: كشفٌ بلا مخازن يمسح الـ VIEW كاملة ويُنتج آلاف
///    السطور التي لا يقرأها أحد، واختيار «حتى تاريخ» هو ما يحوّل العرض من لحظة إلى سجل.
/// ── The sheet opens automatically on entry: a store-less statement sweeps the whole view
///    into thousands of rows nobody reads, and choosing "as of" is what turns a moment into
///    a record.
///
/// ── الرصيد الحالي والتاريخي قالب واحد بمعطيين مختلفين: «حتى تاريخ» يعيد بناء الرصيد من
///    دفتر الحركة، فتكون ورقة نهاية العام قابلة للطباعة والتوقيع كأي كشف آخر.
/// ── Current and historical are one template with two parameters: "as of" rebuilds the
///    balance from the movement ledger, so an end-of-year sheet prints and signs like any
///    other statement.
class StockBalancesScreen extends ConsumerStatefulWidget {
  const StockBalancesScreen({super.key});

  @override
  ConsumerState<StockBalancesScreen> createState() =>
      _StockBalancesScreenState();
}

class _StockBalancesScreenState extends ConsumerState<StockBalancesScreen> {
  bool _busy = false;

  /// ترتيب الأعمدة الظاهرة — `null` حتى يغيّره المستخدم فتُطبَّق أساسيات القالب
  /// The visible column order — null until the user changes it, then the template's basics.
  List<String>? _columnOrder;

  /// مستوى التجميع الذي بُنيت عليه اختيارات الأعمدة الحالية — تغيّره في النافذة يُسقط
  /// الترتيب المحفوظ، لأن أعمدة القالب نفسها تتغير مع المستوى (صنف × مخزن يُظهر عمودي
  /// الصنف والمخزن، ومجموعة رئيسية لا يُظهرهما أصلاً).
  /// The grouping level the current column choices were made on — changing it drops the
  /// saved order, because the template's columns change with the level (item × store shows
  /// both item and store; a main-group level shows neither by default).
  BalanceGroupBy? _columnsLevel;

  @override
  void initState() {
    super.initState();

    // ── المزود غير `autoDispose` يشارك بين كل فتحات الشاشة، وبناء مزوده لا يجلب شيئاً:
    //    التصفير يمنع وميض آخر كشف شُغِّل سابقاً — وهو جذر شكوى المعطيات العالقة.
    // ── The non-autoDispose provider is shared across opens and its build fetches nothing:
    //    the wipe stops the last run statement from flashing up — the stale-parameters bug.
    //
    // التصفير مؤجَّل إلى ما بعد الإطار: تعديل مزود أثناء بناء الشجرة يُطلق شرط Riverpod.
    // The wipe waits for the frame: mutating a provider mid-build trips Riverpod's assertion.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      ref.read(balancesProvider.notifier).resetTransient();
      _openFilter();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(balancesProvider);
    final auth = ref.watch(authNotifierProvider);
    final canPrint = auth.can(Perm.storesReportsPrint);
    final canExport = auth.can(Perm.storesReportsExport);
    final hasRows = state.rows.isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('أرصدة المخازن'),
        actions: [
          IconButton(
            tooltip: 'معطيات الكشف',
            onPressed: _openFilter,
            icon: const Icon(Icons.tune_rounded),
          ),
          // الأعمدة أداة لا زينة: نفس القالب يعرض الصنف والمخزن أو يقرأ بالمجموعة كاملة
          // Columns are a tool, not a decoration: one template reads by item and store or by
          // whole group.
          IconButton(
            tooltip: 'أعمدة العرض',
            onPressed: state.filter != null || hasRows ? _openColumns : null,
            icon: const Icon(Icons.view_column_rounded),
          ),
          if (canPrint)
            IconButton(
              tooltip: 'طباعة',
              onPressed: _busy || !hasRows ? null : () => _export(print: true),
              icon: const Icon(Icons.print_outlined),
            ),
          if (canExport)
            PopupMenuButton<String>(
              tooltip: 'تصدير',
              enabled: hasRows && !_busy,
              onSelected: (value) async {
                if (value == 'pdf') await _export();
                if (value == 'xlsx') await _exportXlsx();
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'pdf', child: Text('مشاركة PDF')),
                PopupMenuItem(value: 'xlsx', child: Text('مشاركة Excel')),
              ],
            ),
        ],
      ),
      body: _body(state),
    );
  }

  // ─────────────────────────── متن الشاشة ───────────────────────────
  Widget _body(BalancesState state) {
    final notifier = ref.read(balancesProvider.notifier);

    if (state.filter == null) {
      return StoreEmptyState(
        icon: Icons.tune_rounded,
        title: 'حدّد معطيات الكشف',
        description: 'المرجع الزمني والمخازن والمجموعات الرئيسية والفرعية '
            'والفئة وفئة الأرصدة ومستوى التجميع والحقول المعروضة والترتيب.',
        actionLabel: 'معطيات الكشف',
        onAction: _openFilter,
      );
    }

    if (state.isLoading) {
      return const StoreLoading(message: 'جارٍ تجهيز الكشف...');
    }

    if (state.error != null) {
      return StoreErrorState(
        message: state.error!,
        onRetry: () => notifier.run(state.filter!),
      );
    }

    if (state.rows.isEmpty) {
      // رسالة صادقة: لا نتائج مطابقة مع ذكر ما ضيّق الكشف فعلاً
      // An honest empty state: no matching rows, naming whatever actually narrowed it.
      return StoreEmptyState(
        icon: Icons.search_off_rounded,
        title: 'لا نتائج مطابقة',
        description: _paramsLine(state),
        actionLabel: 'تعديل المعطيات',
        onAction: _openFilter,
      );
    }

    return _sheet(state);
  }

  /// القالب الرسمي بخمسة مكوّنات لا غير: ترويسة · عنوان · جدول · ملخص · تذييل
  /// The official template with exactly five parts: letterhead · title · table · summary ·
  /// footer.
  Widget _sheet(BalancesState state) {
    final filter = state.filter!;
    final reference = ref.watch(storeReferenceProvider).value;
    final letterhead = ReportLetterheadInfo.fromConfig(
      ref.watch(appConfigNotifierProvider).config,
    );

    return Column(
      children: [
        Expanded(
          child: ReportZoomView(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: ReportA4Sheet(
                orientation: ReportSheetOrientation.landscape,
                maxPageWidth: 1240,
                // 1) الترويسة الرسمية
                // 1) the official letterhead.
                header: ReportLetterheadBranding(info: letterhead),
                // 2) العنوان ومرجع الزمن والمخازن عند التخصيص فقط
                // 2) the title, with the as-of date and stores only when customised.
                title: _title(filter, reference),
                // 3) الجدول بسطر تجميعه و 4) ملخصه — مكوّنان متتابعان داخل المتن
                // 3) the table with its totals row and 4) its summary — two parts in the body.
                body: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ReportDataTable<StockBalanceRow>(
                      columns: _columnsFor(filter),
                      rows: state.rows,
                      totals: ReportTotals.balances(state.rows),
                    ),
                    const SizedBox(height: 8),
                    // إحصاءات الخادم نفسها لا مجموع ما على الصفحة: صفحة واحدة من كشف
                    // أكبر لا تختلق مجاميعها الخاصة
                    // The server's own figures, never a sum of the page: one page of a
                    // larger statement invents no totals of its own.
                    ReportStatsBand(
                      title: 'إحصاءات الكشف',
                      fields: _statsFields(state),
                    ),
                    if (state.pages > 1) ...[
                      const SizedBox(height: 6),
                      Text(
                        'تنبيه: الكشف يحمل ${state.total} سطراً وتعرض هذه الصفحة '
                        '${state.rows.length} منها — التنقل بين الصفحات أسفل الشاشة.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 9.5,
                          color: AppColors.warning,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
                // 5) التذييل الرسمي — مخازن: أمين المخزن لا أمين الصندوق
                // 5) the official footer — stores: the storekeeper's slot, not the cashier's.
                footer: const ReportSignatureFooter(
                  keeper: ReportSignatureFooter.storekeeper,
                ),
              ),
            ),
          ),
        ),
        if (state.pages > 1) _pager(state),
      ],
    );
  }

  /// شريط الصفحات: كشف كبير يُجلب مئة سطر في الصفحة، والتنقل يبقى طلباً للخادم بمعطياته
  /// The pager: a large statement arrives 200 rows a page, and paging stays a server call
  /// with the same parameters.
  Widget _pager(BalancesState state) {
    final notifier = ref.read(balancesProvider.notifier);

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: [
          TextButton.icon(
            onPressed: state.isLoading || state.page <= 1
                ? null
                : () => notifier.goToPage(state.page - 1),
            // في القراءة العربية «السابق» إلى اليمين
            // In Arabic reading, "previous" points right.
            icon: const Icon(Icons.chevron_right_rounded, size: 18),
            label: const Text('السابق'),
          ),
          Expanded(
            child: Text(
              'صفحة ${state.page} من ${state.pages} — ${state.total} سطر',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: state.isLoading || state.page >= state.pages
                ? null
                : () => notifier.goToPage(state.page + 1),
            icon: const Icon(Icons.chevron_left_rounded, size: 18),
            label: const Text('التالي'),
          ),
        ],
      ),
    );
  }

  /// عنوان الكشف: «كشف أرصدة المخازن» ثم مرجع الزمن والمخازن وفئة الأرصدة عند التخصيص
  /// The statement's title: the headline, then the as-of date, stores and balance class
  /// when customised.
  Widget _title(BalanceFilter filter, StoreReference? reference) {
    final stores = _storesLine(filter, reference);

    return Column(
      children: [
        const Text(
          'كشف أرصدة المخازن',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.3,
          ),
        ),
        // مرجع الزمن لا يُذكر إلا في الكشف التاريخي: الرصيد الحالي لا يحمل تاريخاً ليس صاحبه
        // The as-of date names itself only in a historical statement: a current balance
        // carries no date that is not its own.
        if (filter.asOfText != null) ...[
          const SizedBox(height: 3),
          Text(
            'حتى تاريخ ${filter.asOfText!}',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        if (stores != null) ...[
          const SizedBox(height: 2),
          Text(
            stores,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        // فئة الأرصدة تُذكر حين تضيّق الكشف: ورقة «السالبة» بلا لفظها تجعل القارئ
        // يظن أنها الكل
        // The class names itself when it narrows: a "negative" sheet without its word
        // reads as if it were everything.
        if (filter.only != BalanceClass.all) ...[
          const SizedBox(height: 2),
          Text(
            'فئة الأرصدة: ${filter.only.label}',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }

  /// سطر المعطيات المختصر للحالة الفارغة — الكشف يُسمّى بما ضيّقه
  /// The empty state's one-line summary — the statement named by what narrowed it.
  String _paramsLine(BalancesState state) {
    final filter = state.filter!;
    final reference = ref.read(storeReferenceProvider).value;
    final parts = <String>[
      'كشف أرصدة المخازن',
      filter.asOfText != null ? 'حتى تاريخ ${filter.asOfText!}' : 'الرصيد الحالي',
      if (filter.only != BalanceClass.all) filter.only.label,
      if (_storesLine(filter, reference) != null) _storesLine(filter, reference)!,
      if (filter.groupNos.isNotEmpty)
        'المجموعات: ${[
          for (final no in filter.groupNos)
            reference?.groupById(no)?.groupName ?? '$no',
        ].join('، ')}',
      if (filter.search.isNotEmpty) 'بحث: ${filter.search}',
    ];

    return parts.join(' — ');
  }

  String? _storesLine(BalanceFilter filter, StoreReference? reference) {
    if (filter.storeNos.isEmpty) return null;

    return 'من مخازن: ${[
      for (final no in filter.storeNos)
        reference?.storeById(no)?.storeName ?? '$no',
    ].join('، ')}';
  }

  // ─────────────────────────── الأعمدة ───────────────────────────
  /// أعمدة القالب بترتيب المستخدم إن وُجد وإلا بأساسيات المستوى
  /// The template's columns in the user's order if set, otherwise the level's basics.
  List<ReportColumn<StockBalanceRow>> _columnsFor(BalanceFilter filter) {
    final template = ReportColumns.balances(filter.groupBy);

    return ReportColumns.ordered(
      template,
      _columnOrder ?? ReportColumns.defaultIds(template),
    );
  }

  /// معرّفات الأعمدة الظاهرة — تُمرَّرة للتصدير فيطابق المطبوع ما على الشاشة
  /// The visible column ids, passed to the exporters so the print matches the screen.
  List<String> _columnIdsFor(BalanceFilter filter) {
    return [
      for (final column in _columnsFor(filter)) column.id,
    ];
  }

  Future<void> _openColumns() async {
    final filter = ref.read(balancesProvider).filter;

    if (filter == null) return;

    final all = ReportColumns.balances(filter.groupBy);

    // لا `cast<Object>` هنا: الأعمدة أنواعها الحقيقية، ولو مُحيَت لانفجر القارئ وقت الرسم.
    // No `cast<Object>` here: columns keep their real types — erasing them explodes at paint.
    final labels = <(String, String)>[
      for (final column in all) (column.id, column.label),
    ];

    final choice = await ReportColumnsSheet.show(
      context,
      labels: labels,
      visible: _columnOrder ?? ReportColumns.defaultIds(all),
      title: 'أعمدة كشف الأرصدة',
    );

    if (choice == null) return;

    setState(() => _columnOrder = choice.columnIds);
  }

  // ─────────────────────────── النافذة ───────────────────────────
  Future<void> _openFilter() async {
    final StoreReference reference;

    // حزمة المراجع تُحمَّل مرة واحدة في المستوى الأعلى؛ إن لم تصل بعد يُنتظر وصولها —
    // والفشل يُعرض لا يُبتلع: شاشة فارغة صامتة تُقرأ عطلاً لا قراراً.
    // The reference bundle loads once upstream; if it has not arrived yet, await it — and
    // a failure is surfaced, never swallowed: a silent empty screen reads as a defect,
    // not a decision.
    try {
      reference = await ref.read(storeReferenceProvider.future);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر تحميل معطيات المخازن: $error'),
          backgroundColor: AppColors.error,
        ),
      );

      return;
    }

    if (!mounted) return;

    final current = ref.read(balancesProvider).filter ?? const BalanceFilter();

    final result = await BalanceFilterSheet.show(
      context,
      initial: current,
      reference: reference,
      // الحقول المعروضه الحالية تورّث للنافذة فتظهر كما هي لا أساسيات القالب
      // The current visible fields are inherited into the sheet, shown as they are,
      // never reset to the template's basics behind the user's back.
      initialColumnIds: _columnOrder,
    );

    if (result == null || !mounted) return;

    // تغيّر مستوى التجميع يغيّر أعمدة القالب نفسها: اختيارات أعمدة مستوى سابق لا معنى لها
    // A new grouping level changes the template's own columns: an old level's choices
    // mean nothing under the new one.
    if (result.filter.groupBy != _columnsLevel) {
      _columnOrder = null;
    }

    _columnsLevel = result.filter.groupBy;

    // الحقول المعروضه المختارة في النافذة تُطبّق هنا — `null` يعني أساسيات المستوى
    // The visible fields picked in the sheet apply here — null means the level's basics.
    final ids = result.columnIds;

    if (ids != null) {
      _columnOrder = ids;
    }

    await ref.read(balancesProvider.notifier).run(result.filter);
  }

  // ─────────────────────────── الإحصاءات ───────────────────────────
  /// حقول شريط الإحصاءات — مصدر واحد للشاشة والمطبوع: سطور · كمية · قيمة · سالبة
  /// The statistics strip's fields — one source for screen and print: rows · qty · value ·
  /// negative.
  List<ReportStatField> _statsFields(BalancesState state) {
    return [
      ReportStatField('rows', 'سطور', '${state.total}', 'primary'),
      ReportStatField('qty', 'الكمية', StoreFormat.qty(state.totalQty), 'neutral'),
      ReportStatField(
        'value',
        'القيمة',
        StoreFormat.money(state.totalValue),
        'neutral',
        emphasis: true,
      ),
      ReportStatField(
        'negative',
        'سطر سالب',
        '${state.negative}',
        state.negative > 0 ? 'error' : 'neutral',
      ),
    ];
  }

  // ─────────────────────────── التصدير ───────────────────────────
  Future<void> _export({bool print = false}) async {
    final state = ref.read(balancesProvider);

    if (state.filter == null || _busy) return;

    if (state.rows.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('لا نتائج للتصدير')));

      return;
    }

    setState(() => _busy = true);

    try {
      final letterhead = ReportLetterheadInfo.fromConfig(
        ref.read(appConfigNotifierProvider).config,
      );

      // الأعمدة الظاهرة تُصدَّر كما هي — المطبوع نسخة مما يُرى لا جدولاً ثابتاً
      // The visible columns are exported as seen: the print is a copy of the screen, not a
      // hard-coded table.
      final bytes = await buildBalancesPdf(
        letterhead: letterhead,
        filter: state.filter!,
        reference: ref.read(storeReferenceProvider).value,
        rows: state.rows,
        totals: ReportTotals.balances(state.rows),
        stats: _statsFields(state),
        columnIds: _columnIdsFor(state.filter!),
      );

      final fileName = 'store-balances-${StoreExporter.stamp()}.pdf';

      if (print) {
        await StoreExporter.print(bytes: bytes, fileName: fileName);
        await ref.read(balancesProvider.notifier).logExport('print');
      } else {
        await StoreExporter.sharePdf(bytes: bytes, fileName: fileName);
        await ref.read(balancesProvider.notifier).logExport('export');
      }
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر التصدير: $error'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportXlsx() async {
    final state = ref.read(balancesProvider);

    if (state.filter == null || _busy) return;

    if (state.rows.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('لا نتائج للتصدير')));

      return;
    }

    setState(() => _busy = true);

    try {
      final bytes = buildBalancesXlsx(
        filter: state.filter!,
        reference: ref.read(storeReferenceProvider).value,
        rows: state.rows,
        totals: ReportTotals.balances(state.rows),
        totalQty: state.totalQty,
        totalValue: state.totalValue,
        negative: state.negative,
        columnIds: _columnIdsFor(state.filter!),
      );

      await StoreExporter.shareXlsx(
        bytes: bytes,
        fileName: 'store-balances-${StoreExporter.stamp()}.xlsx',
        subject: 'أرصدة المخازن',
      );

      await ref.read(balancesProvider.notifier).logExport('export');
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر التصدير: $error'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
