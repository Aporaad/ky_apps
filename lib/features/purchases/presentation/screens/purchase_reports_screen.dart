import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../../app_config/presentation/providers/app_config_notifier.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/purchase_meta_models.dart';
import '../../data/models/purchase_parse.dart';
import '../providers/purchases_providers.dart';
import '../utils/purchase_excel_builder.dart';
import '../utils/purchase_report_pdf_builder.dart';
import '../widgets/purchase_ui.dart';

/// تقارير المشتريات — معطيات عند الفتح ثم ملخص وتوزيعات وجدول مستندات
/// The purchases report — parameters on open, then summary, distributions and a document table.
class PurchaseReportsScreen extends ConsumerStatefulWidget {
  const PurchaseReportsScreen({super.key});

  @override
  ConsumerState<PurchaseReportsScreen> createState() => _PurchaseReportsScreenState();
}

class _PurchaseReportsScreenState extends ConsumerState<PurchaseReportsScreen> {
  PurchaseReportParams _params = PurchaseReportParams(
    fromDate: DateTime(DateTime.now().year, 1, 1),
    toDate: DateTime.now(),
  );

  bool _asked = false;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final report = ref.watch(purchaseReportProvider(_params));

    return Scaffold(
      appBar: AppBar(
        title: const Text('تقارير المشتريات'),
        actions: [
          PermissionGate(
            code: Perm.purchasesReportsPrint,
            child: IconButton(
              tooltip: 'طباعة وتصدير',
              icon: const Icon(Icons.ios_share_rounded),
              onPressed: () => _openExport(),
            ),
          ),
          IconButton(
            tooltip: 'المعطيات',
            icon: const Icon(Icons.tune_rounded),
            onPressed: _openParams,
          ),
        ],
      ),
      body: report.when(
        loading: () => PurchaseUi.loading(context),
        error: (error, _) => PurchaseUi.error(
          error.toString(),
          () => ref.invalidate(purchaseReportProvider(_params)),
        ),
        data: (data) {
          if (!_asked) {
            _asked = true;
            Future.microtask(_openParams);
          }

          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              _summary(data.summary),
              const SizedBox(height: 12),
              _section(
                'التوزيع الشهري (بمعادل الريال)',
                data.monthly.isEmpty
                    ? PurchaseUi.empty('لا بيانات في هذه المدة')
                    : Column(
                        children: [
                          for (final point in data.monthly)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 76,
                                    child: Text(
                                      point.month,
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
                                  ),
                                  Expanded(
                                    child: LinearProgressIndicator(
                                      value: _ratio(point.invoiceBase, _maxMonthly(data.monthly)),
                                      minHeight: 8,
                                      backgroundColor: AppColors.divider,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  PurchaseUi.totalPill(
                                    'صافي',
                                    purchaseNumber(point.netBase),
                                    color: AppColors.success,
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
              ),
              const SizedBox(height: 12),
              _section(
                'أعلى الموردين',
                data.suppliers.isEmpty
                    ? PurchaseUi.empty('لا بيانات')
                    : Column(
                        children: [
                          for (final supplier in data.suppliers.take(10))
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      supplier.name,
                                      softWrap: true,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                  PurchaseUi.totalPill(
                                    'معادل',
                                    purchaseNumber(supplier.netBase),
                                    color: AppColors.primary,
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
              ),
              const SizedBox(height: 12),
              _section(
                'حسب نوع السداد',
                Column(
                  children: [
                    for (final type in data.types)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${type.label} · ${type.invoiceCount} فاتورة',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            PurchaseUi.totalPill('قيمة', purchaseNumber(type.invoiceBase)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _section(
                'حسب العملة',
                Column(
                  children: [
                    for (final currency in data.currencies)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'عملة ${currency.curNo} · ${currency.invoiceCount} فاتورة',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            PurchaseUi.totalPill(
                              'أصلية',
                              purchaseNumber(currency.invoiceAmount),
                            ),
                            const SizedBox(width: 6),
                            PurchaseUi.totalPill(
                              'معادل',
                              purchaseNumber(currency.invoiceBase),
                              color: AppColors.success,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _section('أعلى الأصناف حركة', _items(data.topItems)),
              const SizedBox(height: 12),
              _section('المستندات', _documents(data.documents)),
              const SizedBox(height: 30),
            ],
          );
        },
      ),
    );
  }

  Widget _summary(PurchaseReportSummary summary) {
    return Container(
      padding: PurchaseUi.cardPadding,
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.15)),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        children: [
          PurchaseUi.totalPill('فواتير', summary.invoiceCount.toString()),
          PurchaseUi.totalPill('صافي الفواتير', purchaseNumber(summary.invoiceNet)),
          PurchaseUi.totalPill('مردودات', summary.returnCount.toString()),
          PurchaseUi.totalPill('صافي المردودات', purchaseNumber(summary.returnNet)),
          PurchaseUi.totalPill('الصافي', purchaseNumber(summary.net)),
          PurchaseUi.totalPill('معادل الريال', purchaseNumber(summary.netBase), color: AppColors.success),
          PurchaseUi.totalPill('متوسط الفاتورة', purchaseNumber(summary.averageInvoice)),
        ],
      ),
    );
  }

  Widget _section(String title, Widget child) {
    return Container(
      width: double.infinity,
      padding: PurchaseUi.cardPadding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }

  Widget _items(List<PurchaseTopItem> items) {
    if (items.isEmpty) return PurchaseUi.empty('لا بيانات');

    return Column(
      children: [
        for (final item in items.take(10))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                Expanded(
                  child: Text(item.name, softWrap: true, style: const TextStyle(fontSize: 12)),
                ),
                PurchaseUi.totalPill('كمية', purchaseNumber(item.netQty)),
                const SizedBox(width: 6),
                PurchaseUi.totalPill('قيمة', purchaseNumber(item.netBase), color: AppColors.success),
              ],
            ),
          ),
      ],
    );
  }

  Widget _documents(List<PurchaseReportDocument> documents) {
    if (documents.isEmpty) return PurchaseUi.empty('لا مستندات في هذه المدة');

    const columns = [
      ('النوع', 80.0),
      ('الرقم', 90.0),
      ('التاريخ', 100.0),
      ('المورد', 190.0),
      ('الصافي', 110.0),
      ('المعادل', 110.0),
      ('القيد', 110.0),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: columns.fold<double>(0, (sum, c) => sum + c.$2),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(vertical: 6),
              color: AppColors.surfaceSubtle,
              child: Row(
                children: [
                  for (final column in columns)
                    SizedBox(
                      width: column.$2,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          column.$1,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            for (final document in documents)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: AppColors.divider)),
                ),
                child: Row(
                  children: [
                    _cell(document.kindLabel, columns[0].$2),
                    _cell('${document.docNo}/${document.docYear}', columns[1].$2),
                    _cell(document.date ?? '—', columns[2].$2),
                    _cell(document.provName ?? '—', columns[3].$2),
                    _cell(purchaseNumber(document.net), columns[4].$2, numeric: true),
                    _cell(purchaseNumber(document.netBase), columns[5].$2, numeric: true),
                    _cell(document.entryNo?.toString() ?? '—', columns[6].$2),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _cell(String text, double width, {bool numeric = false}) {
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: numeric
            ? FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(text, style: const TextStyle(fontSize: 12)),
              )
            : Text(text, softWrap: true, style: const TextStyle(fontSize: 12, height: 1.35)),
      ),
    );
  }

  double _maxMonthly(List<PurchaseMonthlyPoint> points) {
    var max = 1.0;
    for (final point in points) {
      if (point.invoiceBase > max) max = point.invoiceBase;
    }
    return max;
  }

  double _ratio(double value, double max) => max <= 0 ? 0 : (value / max).clamp(0, 1);

  Future<void> _openExport() async {
    final report = ref.read(purchaseReportProvider(_params)).value;

    if (report == null) {
      _message('لم يُحمَّل التقرير بعد');
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 4),
              child: Text('طباعة وتصدير', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
            ListTile(
              dense: true,
              leading: const Icon(Icons.print_rounded),
              title: const Text('طباعة PDF'),
              onTap: () {
                Navigator.pop(sheet);
                _printPdf(report);
              },
            ),
            ListTile(
              dense: true,
              leading: const Icon(Icons.picture_as_pdf_rounded),
              title: const Text('مشاركة PDF'),
              onTap: () {
                Navigator.pop(sheet);
                _sharePdf(report);
              },
            ),
            PermissionGate(
              code: Perm.purchasesReportsExport,
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.table_chart_outlined),
                title: const Text('تصدير Excel (XLSX)'),
                onTap: () {
                  Navigator.pop(sheet);
                  _shareExcel(report);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  ReportLetterheadInfo _letterhead() =>
      ReportLetterheadInfo.fromConfig(ref.read(appConfigNotifierProvider).config);

  String? _printedBy() {
    final user = ref.read(authNotifierProvider).user;
    if (user == null) return null;
    return user.nameAr ?? user.nameEn ?? user.username;
  }

  Future<void> _printPdf(PurchaseReport report) async {
    if (_busy) return;
    setState(() => _busy = true);

    try {
      final bytes = await buildPurchaseReportPdf(
        letterhead: _letterhead(),
        report: report,
        params: _params,
        printedBy: _printedBy(),
      );
      await Printing.layoutPdf(onLayout: (_) async => bytes);
      await ref.read(purchasesRepositoryProvider).logReportActivity();
    } catch (_) {
      _message('تعذّرت الطباعة — تحقّق من إعدادات الطابعة');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sharePdf(PurchaseReport report) async {
    if (_busy) return;
    setState(() => _busy = true);

    try {
      final bytes = await buildPurchaseReportPdf(
        letterhead: _letterhead(),
        report: report,
        params: _params,
        printedBy: _printedBy(),
      );
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'purchases-report-${PurchaseExporter.stamp()}.pdf',
      );
      await ref.read(purchasesRepositoryProvider).logReportActivity();
    } catch (_) {
      _message('تعذّر تصدير الملف');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareExcel(PurchaseReport report) async {
    if (_busy) return;
    setState(() => _busy = true);

    try {
      final bytes = buildPurchaseReportExcel(report: report, params: _params);
      await PurchaseExporter.shareXlsx(
        bytes: bytes,
        fileName: 'purchases-report-${PurchaseExporter.stamp()}.xlsx',
        subject: 'تقرير المشتريات',
      );
      await ref.read(purchasesRepositoryProvider).logReportActivity();
    } catch (_) {
      _message('تعذّر تصدير ملف Excel');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _openParams() async {
    final from = _params.fromDate ?? DateTime(DateTime.now().year, 1, 1);
    final to = _params.toDate ?? DateTime.now();

    final picked = await showDialog<PurchaseReportParams>(
      context: context,
      builder: (dialog) => _ParamsDialog(
        initial: _params,
        from: from,
        to: to,
      ),
    );

    if (picked != null) setState(() => _params = picked);
  }
}

/// حوار معطيات التقرير — المدة والنوع ونوع السداد والحالة
/// The report parameters dialog — period, kind, payment type and status.
class _ParamsDialog extends StatefulWidget {
  const _ParamsDialog({required this.initial, required this.from, required this.to});

  final PurchaseReportParams initial;
  final DateTime from;
  final DateTime to;

  @override
  State<_ParamsDialog> createState() => _ParamsDialogState();
}

class _ParamsDialogState extends State<_ParamsDialog> {
  late DateTime _from = widget.from;
  late DateTime _to = widget.to;
  late String _type = widget.initial.type;
  late String? _status = widget.initial.status;
  late int? _billType = widget.initial.billType;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('معطيات التقرير'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: _dateButton('من', _from, (value) => setState(() => _from = value))),
                  const SizedBox(width: 8),
                  Expanded(child: _dateButton('إلى', _to, (value) => setState(() => _to = value))),
                ],
              ),
              const SizedBox(height: 12),
              Text('النوع', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              Wrap(
                spacing: 8,
                children: [
                  for (final entry in const {'all': 'الكل', 'invoice': 'فواتير', 'return': 'مردودات'}.entries)
                    ChoiceChip(
                      label: Text(entry.value, style: const TextStyle(fontSize: 11.5)),
                      selected: _type == entry.key,
                      onSelected: (_) => setState(() => _type = entry.key),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text('نوع السداد', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('الكل', style: TextStyle(fontSize: 11.5)),
                    selected: _billType == null,
                    onSelected: (_) => setState(() => _billType = null),
                  ),
                  ChoiceChip(
                    label: const Text('نقدي', style: TextStyle(fontSize: 11.5)),
                    selected: _billType == 1,
                    onSelected: (_) => setState(() => _billType = 1),
                  ),
                  ChoiceChip(
                    label: const Text('آجل', style: TextStyle(fontSize: 11.5)),
                    selected: _billType == 2,
                    onSelected: (_) => setState(() => _billType = 2),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text('الحالة', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('الكل', style: TextStyle(fontSize: 11.5)),
                    selected: _status == null,
                    onSelected: (_) => setState(() => _status = null),
                  ),
                  ChoiceChip(
                    label: const Text('مرحّلة', style: TextStyle(fontSize: 11.5)),
                    selected: _status == 'posted',
                    onSelected: (_) => setState(() => _status = 'posted'),
                  ),
                  ChoiceChip(
                    label: const Text('غير مرحّلة', style: TextStyle(fontSize: 11.5)),
                    selected: _status == 'unposted',
                    onSelected: (_) => setState(() => _status = 'unposted'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            PurchaseReportParams(
              fromDate: _from,
              toDate: _to,
              type: _type,
              billType: _billType,
              status: _status,
            ),
          ),
          child: const Text('عرض'),
        ),
      ],
    );
  }

  Widget _dateButton(String label, DateTime value, ValueChanged<DateTime> onPicked) {
    return OutlinedButton(
      onPressed: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: value,
          firstDate: DateTime(2015),
          lastDate: DateTime.now(),
        );

        if (picked != null) onPicked(picked);
      },
      child: Text(
        '$label ${purchaseFormatDate(value)}',
        style: const TextStyle(fontSize: 11.5),
      ),
    );
  }
}
