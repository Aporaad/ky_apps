import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../../../core/widgets/report_a4_sheet.dart';
import '../../../../core/widgets/report_letterhead_branding.dart';
import '../../../../core/widgets/report_zoom_view.dart';
import '../../../app_config/data/models/app_config_model.dart';
import '../../../app_config/presentation/providers/app_config_notifier.dart';
import '../../data/models/voucher_model.dart';
import '../../data/repositories/finance_repository.dart';
import '../providers/finance_doc_prefs_provider.dart';
import '../providers/finance_providers.dart';
import '../utils/finance_document_fields.dart';
import '../utils/finance_document_tables.dart';
import '../utils/finance_excel_builder.dart';
import '../utils/finance_export.dart';
import '../utils/voucher_pdf_builder.dart';
import '../widgets/doc_customize_sheet.dart';
import '../widgets/entry_lines_table.dart';
import '../widgets/finance_document_view_parts.dart';
import 'worker_withdrawal_form_screen.dart';

/// شاشة عرض مسحوبة العاملين بقالبين: «سند» و«قيد»، مطابقة لتصميم شاشة سند الصرف
/// ومستقلة تماماً بصلاحيات ومسارات مسحوبات العاملين.
class WorkerWithdrawalViewScreen extends ConsumerStatefulWidget {
  final int no;
  final int year;
  final FinanceDocumentTemplate initialTemplate;

  const WorkerWithdrawalViewScreen({
    super.key,
    required this.no,
    required this.year,
    this.initialTemplate = FinanceDocumentTemplate.voucher,
  });

  @override
  ConsumerState<WorkerWithdrawalViewScreen> createState() =>
      _WorkerWithdrawalViewScreenState();
}

class _WorkerWithdrawalViewScreenState
    extends ConsumerState<WorkerWithdrawalViewScreen> {
  late FinanceDocumentTemplate _template = widget.initialTemplate;
  bool _busy = false;

  String get _title => 'مسحوبة عاملية';

  ReportLetterheadInfo _letterhead(AppConfigModel config) =>
      ReportLetterheadInfo.fromConfig(config);

  @override
  Widget build(BuildContext context) {
    final key = (no: widget.no, year: widget.year);
    final detail = ref.watch(workerWithdrawalDetailProvider(key));
    final config = ref.watch(appConfigNotifierProvider).config;
    final prefs = ref.watch(financeDocPrefsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('$_title ${widget.no}/${widget.year}'),
        actions: [
          detail.maybeWhen(
            data:
                (value) =>
                    value.summary.isEditable
                        ? PermissionGate(
                          code: Perm.workerWithdrawalsUpdate,
                          child: IconButton(
                            tooltip: 'تعديل المسحوبة',
                            onPressed: _busy ? null : () => _edit(value),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                        )
                        : const SizedBox.shrink(),
            orElse: () => const SizedBox.shrink(),
          ),
          PermissionGate(
            code: Perm.workerWithdrawalsPrint,
            child: IconButton(
              tooltip: 'طباعة',
              onPressed:
                  _busy
                      ? null
                      : () {
                        final current = detail.asData?.value;
                        if (current != null) _print(current);
                      },
              icon: const Icon(Icons.print_outlined),
            ),
          ),
          PermissionGate(
            code: Perm.workerWithdrawalsExport,
            child: PopupMenuButton<String>(
              tooltip: 'تصدير',
              enabled: !_busy,
              icon: const Icon(Icons.file_download_outlined),
              onSelected: (value) {
                final current = detail.asData?.value;
                if (current == null) return;
                if (value == 'pdf') {
                  _exportPdf(current);
                } else {
                  _exportExcel(current);
                }
              },
              itemBuilder:
                  (_) => const [
                    PopupMenuItem(value: 'pdf', child: Text('تصدير PDF')),
                    PopupMenuItem(value: 'excel', child: Text('تصدير Excel')),
                  ],
            ),
          ),
          IconButton(
            tooltip: 'تخصيص المستند',
            onPressed: () => showFinanceDocCustomize(context),
            icon: const Icon(Icons.tune_outlined),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SegmentedButton<FinanceDocumentTemplate>(
              segments: const [
                ButtonSegment(
                  value: FinanceDocumentTemplate.voucher,
                  label: Text('قالب السند'),
                  icon: Icon(Icons.receipt_long_outlined, size: 16),
                ),
                ButtonSegment(
                  value: FinanceDocumentTemplate.entry,
                  label: Text('قالب القيد'),
                  icon: Icon(Icons.menu_book_outlined, size: 16),
                ),
              ],
              selected: {_template},
              onSelectionChanged:
                  (value) => setState(() => _template = value.first),
            ),
          ),
        ),
      ),
      body: detail.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error:
            (error, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 40,
                      color: AppColors.error,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      error.toString(),
                      textAlign: TextAlign.center,
                      softWrap: true,
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed:
                          () => ref.invalidate(
                            workerWithdrawalDetailProvider(key),
                          ),
                      icon: const Icon(Icons.refresh),
                      label: const Text('إعادة المحاولة'),
                    ),
                  ],
                ),
              ),
            ),
        data:
            (voucher) => Column(
              children: [
                if (!voucher.summary.isEditable) _readOnlyBanner(voucher),
                Expanded(
                  child: ReportZoomView(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                      child: ReportA4Sheet(
                        header:
                            prefs.showLetterhead
                                ? ReportLetterheadBranding(
                                  info: _letterhead(config),
                                )
                                : null,
                        title: Column(
                          children: [
                            FinanceDocumentTitle(_documentTitle(voucher)),
                            FinanceIdentityLine(
                              identity: financeVoucherIdentity(
                                voucher,
                                _template,
                              ),
                            ),
                          ],
                        ),
                        body: _body(voucher, prefs),
                        footer:
                            prefs.showSignatures
                                ? Column(
                                  children: [
                                    FinanceSignatureSlots(
                                      labels:
                                          _template ==
                                                  FinanceDocumentTemplate.entry
                                              ? const [
                                                'توقيع المحاسب',
                                                'توقيع أمين الصندوق',
                                                'توقيع المدير',
                                              ]
                                              : const [
                                                'توقيع المستلم',
                                                'توقيع أمين الصندوق',
                                                'توقيع المدير',
                                              ],
                                    ),
                                    const SizedBox(height: 8),
                                    const FinanceIssueLine(),
                                  ],
                                )
                                : null,
                      ),
                    ),
                  ),
                ),
              ],
            ),
      ),
    );
  }

  String _documentTitle(VoucherDetail detail) {
    const title = 'سند مسحوبات عاملين';
    return _template == FinanceDocumentTemplate.entry ? 'قيد $title' : title;
  }

  Widget _body(VoucherDetail detail, FinanceDocPrefs prefs) {
    final entry = _template == FinanceDocumentTemplate.entry;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FinanceFieldsGrid(fields: financeVoucherFields(detail, _template)),
        const SizedBox(height: 10),
        if (entry)
          EntryLinesTable(lines: detail.entryLines, prefs: prefs)
        else if (detail.lines.isNotEmpty)
          FinanceDataTable(
            data: FinanceDocumentTable.voucher(
              detail.lines,
              subDetails: prefs.showSubDetails,
            ),
            fontSize: prefs.fontSize,
          ),
        const SizedBox(height: 10),
        FinanceSummaryLine(summary: financeVoucherSummary(detail, _template)),
        const SizedBox(height: 8),
        FinanceAuditLine(audit: detail.audit),
      ],
    );
  }

  Widget _readOnlyBanner(VoucherDetail detail) => Container(
    width: double.infinity,
    color: AppColors.warning.withValues(alpha: .10),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    child: Row(
      children: [
        Icon(Icons.lock_outline, size: 16, color: AppColors.warning),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            detail.summary.isLinked
                ? 'هذه المسحوبة مرتبطة بمصدر آخر — تُدار من مصدرها'
                : 'بنية المسحوبة لا تسمح بالتعديل — للعرض فقط',
            softWrap: true,
            style: const TextStyle(fontSize: 11.5),
          ),
        ),
      ],
    ),
  );

  Future<void> _edit(VoucherDetail voucher) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => WorkerWithdrawalFormScreen(existing: voucher.summary.key),
      ),
    );
    if (saved == true && mounted) {
      ref.invalidate(
        workerWithdrawalDetailProvider((no: widget.no, year: widget.year)),
      );
      ref.invalidate(workerWithdrawalsProvider);
    }
  }

  Future<Uint8List> _pdf(VoucherDetail voucher) => buildFinanceVoucherPdf(
    letterhead: _letterhead(ref.read(appConfigNotifierProvider).config),
    detail: voucher,
    template: _template,
    prefs: ref.read(financeDocPrefsProvider),
  );

  Future<void> _print(VoucherDetail voucher) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _pdf(voucher);
      await Printing.layoutPdf(onLayout: (_) async => bytes);
      _log(FinanceActivity.print);
    } catch (_) {
      _message('تعذّرت الطباعة');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportPdf(VoucherDetail voucher) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _pdf(voucher);
      await FinanceExporter.sharePdf(
        bytes: bytes,
        fileName:
            'worker-withdrawal-${widget.no}-${widget.year}-'
            '${FinanceExporter.stamp()}.pdf',
        subject: '$_title ${widget.no}/${widget.year}',
      );
      _log(FinanceActivity.export);
    } catch (_) {
      _message('تعذّر تصدير الملف');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportExcel(VoucherDetail voucher) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await FinanceExporter.shareXlsx(
        bytes: buildFinanceVoucherExcel(detail: voucher),
        fileName:
            'worker-withdrawal-${widget.no}-${widget.year}-'
            '${FinanceExporter.stamp()}.xlsx',
        subject: '$_title ${widget.no}/${widget.year}',
      );
      _log(FinanceActivity.export);
    } catch (_) {
      _message('تعذّر تصدير Excel');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _log(FinanceActivity action) {
    ref
        .read(financeRepositoryProvider)
        .logWorkerWithdrawalActivity(widget.no, widget.year, action)
        .catchError((Object _) {});
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}
