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
import '../../data/models/sales_parse.dart';
import '../../data/models/sales_report_model.dart';
import '../providers/sales_providers.dart';
import '../utils/sales_report_excel_builder.dart';
import '../utils/sales_report_pdf_builder.dart';
import '../widgets/sales_items_table.dart';
import '../widgets/sales_report_charts.dart';
import '../widgets/sales_report_params_dialog.dart';
import '../widgets/sales_report_stats.dart';
import '../widgets/sales_section_card.dart';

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

  ReportLetterheadInfo _letterhead() =>
      ReportLetterheadInfo.fromConfig(ref.read(appConfigNotifierProvider).config);

  @override
  void initState() {
    super.initState();
    // لا تقرير بعد — يُفتح حوار المعطيات أول مرة فقط.
    // No report yet — the params dialog opens only on the first build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(salesReportProvider).report == null) _openParams();
    });
  }

  Future<void> _openParams() async {
    final options = ref.read(salesInvoiceFilterOptionsProvider).value ??
        SalesFilterOptions.empty;
    if (!mounted) return;
    final params = await showDialog<SalesReportParams>(
      context: context,
      builder: (_) => SalesReportParamsDialog(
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
        title: const Text('تقارير المبيعات',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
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
                onSelected: (v) =>
                    v == 'pdf' ? _exportPdf(state.report!) : _exportExcel(state.report!),
                itemBuilder: (_) => const [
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
    if (state.isLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 14),
            Text('جارٍ إنشاء التقرير...',
                style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
          ],
        ),
      );
    }

    if (state.error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off_rounded, size: 52, color: AppColors.error),
              const SizedBox(height: 14),
              Text(state.error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _openParams,
                icon: const Icon(Icons.tune_rounded),
                label: const Text('إعادة المعطيات'),
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary, foregroundColor: Colors.white),
              ),
            ],
          ),
        ),
      );
    }

    final report = state.report;
    if (report == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.query_stats_rounded, size: 56, color: AppColors.textMuted),
              const SizedBox(height: 14),
              Text('أدخل معطيات التقرير',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary)),
              const SizedBox(height: 6),
              Text('اختر المدة والعوامل لعرض إحصاءات المبيعات.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _openParams,
                icon: const Icon(Icons.tune_rounded),
                label: const Text('إدخال المعطيات'),
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary, foregroundColor: Colors.white),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(salesReportProvider.notifier).rerun(),
      child: ReportZoomView(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SalesReportStats(summary: report.summary),
              const SizedBox(height: 10),
              SalesSectionCard(
                title: 'التوزيع حسب حالة السداد',
                icon: Icons.donut_small_rounded,
                child: SalesDonutChart(
                  slices: [
                    for (final s in report.byStatus)
                      (label: s.key, value: s.amount),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              SalesSectionCard(
                title: 'المبيعات حسب الشهر',
                icon: Icons.bar_chart_rounded,
                child: SalesBarChart(
                  bars: [
                    for (final m in report.byMonth)
                      (label: m.key, value: m.amount),
                  ],
                  format: salesNumber,
                ),
              ),
              const SizedBox(height: 10),
              if (report.topItems.isNotEmpty)
                SalesSectionCard(
                  title: 'أعلى الأصناف مبيعاً',
                  icon: Icons.inventory_2_rounded,
                  child: SalesBarChart(
                    bars: [
                      for (final r in report.topItems)
                        (label: r.label, value: r.value),
                    ],
                    format: salesNumber,
                  ),
                ),
              if (report.topItems.isNotEmpty) const SizedBox(height: 10),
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
                  // كل الأعمدة على الشاشة دائماً: العميل أعرض والأرقام متقاربة.
                  // All columns on screen always: customer wider, numbers close in size.
                  flexes: const [1.3, 1.5, 2.6, 1.2, 1.2, 1.2, 1.3],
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
                  rightAlign: const [false, false, true, false, false, false, false],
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
          bytes: bytes, filename: 'sales-report-${SalesExporter.stamp()}.pdf');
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
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }
}
