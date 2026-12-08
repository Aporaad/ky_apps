import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../../../core/widgets/report_zoom_view.dart';
import '../../../app_config/presentation/providers/app_config_notifier.dart';
import '../../data/models/sales_filter_options_model.dart';
import '../../data/models/sales_invoice_summary_model.dart';
import '../../data/models/sales_parse.dart';
import '../../data/models/sales_report_model.dart';
import '../../data/models/sales_return_model.dart';
import '../providers/sales_providers.dart';
import '../utils/sales_report_excel_builder.dart';
import '../utils/sales_report_pdf_builder.dart';
import '../widgets/sales_items_table.dart';
import '../widgets/sales_report_charts.dart';
import '../widgets/sales_report_params_dialog.dart';
import '../widgets/sales_report_stats.dart';
import '../widgets/sales_section_card.dart';
import 'sales_invoice_view_screen.dart';
import 'sales_return_view_screen.dart';

/// شاشة تقارير المبيعات: حوار معطيات عند الفتح، ثم لوحة إحصائية + رسوم + جدول + طباعة/تصدير.
/// The sales-reports screen: a params dialog on open, then a stats dashboard + charts + a detail
/// table, with print/export. Nothing is fetched until the user supplies the parameters.
class SalesReportsScreen extends ConsumerStatefulWidget {
  const SalesReportsScreen({super.key});

  @override
  ConsumerState<SalesReportsScreen> createState() => _SalesReportsScreenState();
}

class _SalesReportsScreenState extends ConsumerState<SalesReportsScreen> {
  bool _busy = false;

  ReportLetterheadInfo _letterhead() => ReportLetterheadInfo.fromConfig(
    ref.read(appConfigNotifierProvider).config,
  );

  @override
  void initState() {
    super.initState();
    // لا تقرير بعد — يُفتح حوار المعطيات أول مرة فقط.
    // No report yet — the params dialog opens only on the first build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(salesReportProvider).report == null)
        // ignore: curly_braces_in_flow_control_structures
        _openParams();
    });
  }

  Future<void> _openParams() async {
    final options =
        ref.read(salesInvoiceFilterOptionsProvider).value ??
        SalesFilterOptions.empty;
    if (!mounted) return;
    final params = await showDialog<SalesReportParams>(
      context: context,
      builder:
          (_) => SalesReportParamsDialog(
            options: options,
            initial: ref.read(salesReportProvider).params,
          ),
    );
    if (params == null) return;
    await ref.read(salesReportProvider.notifier).run(params);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(salesReportProvider);
    ref.watch(salesInvoiceFilterOptionsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'تقارير المبيعات',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: _openParams,
            icon: const Icon(Icons.tune_rounded, size: 21),
            tooltip: 'تعديل المعطيات',
          ),
          if (state.report != null)
            PermissionGate(
              code: Perm.salesReportsPrint,
              child: IconButton(
                onPressed: _busy ? null : () => _print(state.report!),
                icon: const Icon(Icons.print_rounded, size: 21),
                tooltip: 'طباعة',
              ),
            ),
          if (state.report != null)
            PermissionGate(
              code: Perm.salesReportsExport,
              child: PopupMenuButton<String>(
                enabled: !_busy,
                tooltip: 'تصدير',
                icon: const Icon(Icons.ios_share_rounded, size: 21),
                onSelected:
                    (v) =>
                        v == 'pdf'
                            ? _exportPdf(state.report!)
                            : _exportExcel(state.report!),
                itemBuilder:
                    (_) => const [
                      PopupMenuItem(value: 'pdf', child: Text('تصدير PDF')),
                      PopupMenuItem(value: 'excel', child: Text('تصدير Excel')),
                    ],
              ),
            ),
        ],
      ),
      body: _buildBody(state),
    );
  }

  Widget _buildBody(SalesReportState state) {
    final report = state.report;
    if (state.isLoading && report == null) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 14),
            Text(
              'جارٍ إنشاء التقرير...',
              style: TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
          ],
        ),
      );
    }

    if (state.error != null && report == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.wifi_off_rounded,
                size: 52,
                color: AppColors.error,
              ),
              const SizedBox(height: 14),
              Text(
                state.error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _openParams,
                icon: const Icon(Icons.tune_rounded),
                label: const Text('إعادة المعطيات'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (report == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.query_stats_rounded,
                size: 56,
                color: AppColors.textMuted,
              ),
              const SizedBox(height: 14),
              Text(
                'أدخل معطيات التقرير',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'اختر المدة والعوامل لعرض إحصاءات المبيعات.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _openParams,
                icon: const Icon(Icons.tune_rounded),
                label: const Text('إدخال المعطيات'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final params = state.params;
    final showMainGroups = (params?.mainGroups.length ?? 0) > 1;
    final showSubGroups = (params?.subGroups.length ?? 0) > 1;
    final selectedPeriod = params?.periodType ?? report.periodType;

    return RefreshIndicator(
      onRefresh: () => ref.read(salesReportProvider.notifier).rerun(),
      child: ReportZoomView(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state.isLoading)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: LinearProgressIndicator(minHeight: 2.5),
                ),
              SalesReportStats(summary: report.summary),
              const SizedBox(height: 5),
              SalesSectionCard(
                title: 'التوزيع حسب نوع الفاتورة والفئة',
                icon: Icons.donut_small_rounded,
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              'التوزيع حسب نوع الفاتورة',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            SalesDonutChart(
                              compact: true,
                              slices: [
                                for (final s in report.byBillType)
                                  (label: s.key, value: s.amount),
                              ],
                            ),
                          ],
                        ),
                      ),
                      VerticalDivider(
                        width: 16,
                        thickness: 1,
                        color: AppColors.border.withValues(alpha: 0.7),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              'التوزيع حسب الفئة',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            SalesDonutChart(
                              compact: true,
                              slices: [
                                for (final c in report.byCategory)
                                  (label: c.key, value: c.amount),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SalesSectionCard(
                title: 'المبيعات حسب الفترة',
                icon: Icons.bar_chart_rounded,
                trailing: _PeriodSelector(
                  selected: selectedPeriod,
                  onSelected:
                      (p) => ref
                          .read(salesReportProvider.notifier)
                          .changePeriodType(p),
                ),
                child: SalesBarChart(
                  bars: [
                    for (final m in report.slicesForPeriod(selectedPeriod))
                      (label: m.key, value: m.amount),
                  ],
                  format: salesNumber,
                ),
              ),
              if (showMainGroups) ...[
                const SizedBox(height: 10),
                SalesSectionCard(
                  title:
                      'المجموعات الرئيسية (${report.mainGroupsStats.length})',
                  icon: Icons.category_rounded,
                  child: SalesDataTable(
                    columns: const [
                      'المجموعة الرئيسية',
                      'عدد المبيعات',
                      'صافي إجمالي المبلغ',
                    ],
                    flexes: const [2.4, 1.1, 1.5],
                    rightAlign: const [true, false, false],
                    emptyMessage: 'لا توجد بيانات للمجموعات الرئيسية',
                    rows: [
                      for (final g in report.mainGroupsStats)
                        [g.name, '${g.salesCount}', salesNumber(g.netAmount)],
                    ],
                  ),
                ),
              ],
              if (showSubGroups) ...[
                const SizedBox(height: 10),
                SalesSectionCard(
                  title: 'المجموعات الفرعية (${report.subGroupsStats.length})',
                  icon: Icons.account_tree_rounded,
                  child: SalesDataTable(
                    columns: const [
                      'المجموعة الفرعية',
                      'عدد المبيعات',
                      'صافي إجمالي المبلغ',
                    ],
                    flexes: const [2.4, 1.1, 1.5],
                    rightAlign: const [true, false, false],
                    emptyMessage: 'لا توجد بيانات للمجموعات الفرعية',
                    rows: [
                      for (final g in report.subGroupsStats)
                        [g.name, '${g.salesCount}', salesNumber(g.netAmount)],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              if (report.topItems.isNotEmpty) ...[
                SalesSectionCard(
                  title: 'أعلى الأصناف مبيعاً (${report.topItems.length})',
                  icon: Icons.inventory_2_rounded,
                  child: SalesTopItemsChart(
                    items: report.topItems,
                    format: salesNumber,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              SalesSectionCard(
                title: 'تفاصيل الفواتير (${report.rows.length})',
                icon: Icons.list_alt_rounded,
                child: SalesDataTable(
                  columns: const [
                    'رقم',
                    'التاريخ',
                    'العميل',
                    'الإجمالي',
                    'الصافي',
                    'المتبقي',
                    'الحالة',
                  ],
                  flexes: const [1.3, 1.5, 2.6, 1.2, 1.2, 1.2, 1.3],
                  linkColumns: const {0},
                  maxVisibleRows: 15,
                  emptyMessage: 'لا توجد فواتير ضمن المعطيات المحددة',
                  onCellTap: (rowIndex, _) {
                    final r = report.rows[rowIndex];
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (_) => SalesInvoiceViewScreen(
                              billKey: SalesBillKey(
                                billNo: r.billNo,
                                year: r.year,
                              ),
                            ),
                      ),
                    );
                  },
                  rows: [
                    for (final r in report.rows)
                      [
                        r.referenceLabel,
                        r.date ?? '—',
                        r.custName.isEmpty ? '—' : r.custName,
                        salesNumber(r.total),
                        salesNumber(r.net),
                        salesNumber(r.remaining),
                        r.paymentStatus?.label ?? '—',
                      ],
                  ],
                  rightAlign: const [
                    false,
                    false,
                    true,
                    false,
                    false,
                    false,
                    false,
                  ],
                  footer: [
                    'المجموع',
                    '${report.rows.length} فواتير',
                    '—',
                    salesNumber(report.summary.total),
                    salesNumber(report.summary.net),
                    salesNumber(report.summary.remaining),
                    '—',
                  ],
                ),
              ),
              const SizedBox(height: 10),
              SalesSectionCard(
                title: 'مردود المبيعات (${report.returnRows.length})',
                icon: Icons.assignment_return_rounded,
                accent: AppColors.error,
                child: SalesDataTable(
                  columns: const [
                    'رقم',
                    'التاريخ',
                    'العميل',
                    'الإجمالي',
                    'الخصم',
                    'الصافي',
                    'النوع',
                  ],
                  flexes: const [1.3, 1.5, 2.6, 1.2, 1.1, 1.2, 1.2],
                  linkColumns: const {0},
                  maxVisibleRows: 50,
                  emptyMessage: 'لا توجد مردودات ضمن المعطيات المحددة',
                  onCellTap: (rowIndex, _) {
                    final r = report.returnRows[rowIndex];
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (_) => SalesReturnViewScreen(
                              returnKey: SalesReturnKey(
                                returnNo: r.returnNo,
                                year: r.year,
                              ),
                            ),
                      ),
                    );
                  },
                  rows: [
                    for (final r in report.returnRows)
                      [
                        r.referenceLabel,
                        r.date ?? '—',
                        r.custName.isEmpty ? '—' : r.custName,
                        salesNumber(r.total),
                        salesNumber(r.discount),
                        salesNumber(r.net),
                        r.billTypeLabel,
                      ],
                  ],
                  rightAlign: const [
                    false,
                    false,
                    true,
                    false,
                    false,
                    false,
                    false,
                  ],
                  footer: [
                    'المجموع',
                    '${report.returnRows.length} مردودات',
                    '—',
                    salesNumber(
                      report.returnRows.fold<double>(
                        0,
                        (s, r) => s + (r.total ?? 0),
                      ),
                    ),
                    salesNumber(
                      report.returnRows.fold<double>(
                        0,
                        (s, r) => s + (r.discount ?? 0),
                      ),
                    ),
                    salesNumber(report.summary.returnsTotal),
                    '—',
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _print(SalesReport report) async {
    final params = ref.read(salesReportProvider).params;
    if (params == null || _busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await buildSalesReportPdf(
        letterhead: _letterhead(),
        report: report,
        params: params,
      );
      await Printing.layoutPdf(onLayout: (_) async => bytes);
      ref.read(salesRepositoryProvider).recordReportActivity(action: 'print');
    } catch (_) {
      _showMessage('تعذّرت الطباعة');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportPdf(SalesReport report) async {
    final params = ref.read(salesReportProvider).params;
    if (params == null || _busy) return;
    setState(() => _busy = true);
    try {
      final Uint8List bytes = await buildSalesReportPdf(
        letterhead: _letterhead(),
        report: report,
        params: params,
      );
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'sales-report-${SalesExporter.stamp()}.pdf',
      );
      ref.read(salesRepositoryProvider).recordReportActivity(action: 'export');
    } catch (_) {
      _showMessage('تعذّر تصدير الملف');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportExcel(SalesReport report) async {
    final params = ref.read(salesReportProvider).params;
    if (params == null || _busy) return;
    setState(() => _busy = true);
    try {
      final bytes = buildSalesReportExcel(report: report, params: params);
      await SalesExporter.shareXlsx(
        bytes: bytes,
        fileName: 'sales-report-${SalesExporter.stamp()}.xlsx',
        subject: 'تقرير المبيعات',
      );
      ref.read(salesRepositoryProvider).recordReportActivity(action: 'export');
    } catch (_) {
      _showMessage('تعذّر تصدير Excel');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _PeriodSelector extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onSelected;

  const _PeriodSelector({required this.selected, required this.onSelected});

  static const _items = <({String key, String label})>[
    (key: 'daily', label: 'يومي'),
    (key: 'weekly', label: 'أسبوعي'),
    (key: 'monthly', label: 'شهري'),
    (key: 'yearly', label: 'سنوي'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final item in _items)
            GestureDetector(
              onTap: () => onSelected(item.key),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color:
                      selected == item.key
                          ? AppColors.primary
                          : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  item.label,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    color:
                        selected == item.key
                            ? Colors.white
                            : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
