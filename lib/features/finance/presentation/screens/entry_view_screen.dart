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
import '../../../../core/widgets/report_signature_footer.dart';
import '../../../../core/widgets/report_zoom_view.dart';
import '../../../app_config/data/models/app_config_model.dart';
import '../../../app_config/presentation/providers/app_config_notifier.dart';
import '../../data/models/finance_form_models.dart';
import '../../data/models/journal_entry_model.dart';
import '../../data/repositories/finance_repository.dart';
import '../providers/finance_doc_prefs_provider.dart';
import '../providers/finance_providers.dart';
import '../utils/entry_pdf_builder.dart';
import '../utils/finance_document_fields.dart';
import '../utils/finance_export.dart';
import '../utils/finance_excel_builder.dart';
import '../widgets/doc_customize_sheet.dart';
import '../widgets/entry_lines_table.dart';
import '../widgets/finance_document_view_parts.dart';
import 'entry_form_screen.dart';

/// شاشة عرض القيد: ورقة على ترويسة الشركة، مع تكبير وتخصيص وطباعة وتصدير
/// The entry view: a sheet on the company letterhead, with zoom, customisation, print and
/// export.
///
/// ── الشاشة لا تعرف تنسيقها الخاص: تقرأ أقسام وحقول `finance_document_fields` نفسها التي
///    يقرأها مولّد PDF ومصنّف Excel، فلا يتأخر مخرج عن آخر.
/// ── The view carries no layout of its own: it reads the same sections and fields the PDF and
///    the Excel read, so no output can lag behind another.
class EntryViewScreen extends ConsumerStatefulWidget {
  final EntryKey entryKey;
  const EntryViewScreen({super.key, required this.entryKey});

  @override
  ConsumerState<EntryViewScreen> createState() => _EntryViewScreenState();
}

class _EntryViewScreenState extends ConsumerState<EntryViewScreen> {
  bool _busy = false;

  String get _module => widget.entryKey.status.module;

  ReportLetterheadInfo _letterhead(AppConfigModel config) =>
      ReportLetterheadInfo.fromConfig(config);

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(entryDetailProvider(widget.entryKey));
    final config = ref.watch(appConfigNotifierProvider).config;
    final prefs = ref.watch(financeDocPrefsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('القيد ${widget.entryKey.entryNo}'),
        actions: [
          detail.maybeWhen(
            data:
                (value) => value.summary.isEditable
                    ? PermissionGate(
                      code: '$_module.update',
                      child: PermissionGate(
                        code:
                            value.summary.isClosing
                                ? Perm.journalClosingCreate
                                : null,
                        child: IconButton(
                          tooltip: 'تعديل القيد',
                          onPressed: _busy ? null : () => _edit(value),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                      ),
                    )
                    : const SizedBox.shrink(),
            orElse: () => const SizedBox.shrink(),
          ),
          PermissionGate(
            code: '$_module.print',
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
            code: '$_module.export',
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
                          () =>
                              ref.invalidate(entryDetailProvider(widget.entryKey)),
                      icon: const Icon(Icons.refresh),
                      label: const Text('إعادة المحاولة'),
                    ),
                  ],
                ),
              ),
            ),
        data:
            (entry) => Column(
              children: [
                if (!entry.summary.isEditable) _readOnlyBanner(entry),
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
                            FinanceDocumentTitle(
                              financeEntryDocumentTitle(entry.summary),
                            ),
                            FinanceIdentityLine(
                              identity: financeEntryIdentity(entry),
                            ),
                          ],
                        ),
                        body: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // أقسام الحقول — بلا مربعات وبثلاثة حقول في الصف فأكثر
                            FinanceSectionGrid(
                              sections: financeEntrySections(entry),
                            ),
                            const SizedBox(height: 10),
                            EntryLinesTable(
                              lines: entry.lines,
                              prefs: prefs,
                            ),
                            const SizedBox(height: 10),
                            // المبلغ والتفقيط في قسم واحد بعد الجدول
                            FinanceSectionGrid(
                              sections: [financeEntryAmountSection(entry)],
                            ),
                            const SizedBox(height: 8),
                            FinanceAuditLine(audit: entry.audit),
                          ],
                        ),
                        footer:
                            prefs.showSignatures
                                ? const ReportSignatureFooter()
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

  /// شارة «للعرض فقط»: تُقال بلا تبرير — سبب المنع في تفاصيل المستند لا فوقه
  /// The read-only banner says only that much. Why editing is refused lives in the document's
  /// own fields; a full-width warning strip above the paper is not where it belongs.
  Widget _readOnlyBanner(JournalEntryDetail entry) {
    final reason =
        entry.summary.voucher != null
            ? 'هذا القيد تابع لسند — يُعدَّل من السند نفسه'
            : 'للعرض فقط';

    return Container(
      width: double.infinity,
      color: AppColors.warning.withValues(alpha: .10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          Icon(Icons.lock_outline, size: 16, color: AppColors.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              reason,
              softWrap: true,
              style: const TextStyle(fontSize: 11.5),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _edit(JournalEntryDetail entry) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder:
            (_) => EntryFormScreen(
              mode: EntryFormData.fromDetail(entry).mode,
              existing: widget.entryKey,
            ),
      ),
    );
    if (saved == true && mounted) {
      ref.invalidate(entryDetailProvider(widget.entryKey));
      ref.invalidate(journalEntriesProvider);
    }
  }

  Future<void> _print(JournalEntryDetail entry) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _pdf(entry);
      await Printing.layoutPdf(onLayout: (_) async => bytes);
      _log(FinanceActivity.print);
    } catch (_) {
      _message('تعذّرت الطباعة');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportPdf(JournalEntryDetail entry) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _pdf(entry);
      await FinanceExporter.sharePdf(
        bytes: bytes,
        fileName: 'entry-${entry.summary.entryNo}-${FinanceExporter.stamp()}.pdf',
        subject: 'قيد رقم ${entry.summary.entryNo}',
      );
      _log(FinanceActivity.export);
    } catch (_) {
      _message('تعذّر تصدير الملف');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportExcel(JournalEntryDetail entry) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await FinanceExporter.shareXlsx(
        bytes: buildFinanceEntryExcel(detail: entry),
        fileName: 'entry-${entry.summary.entryNo}-${FinanceExporter.stamp()}.xlsx',
        subject: 'قيد رقم ${entry.summary.entryNo}',
      );
      _log(FinanceActivity.export);
    } catch (_) {
      _message('تعذّر تصدير Excel');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<Uint8List> _pdf(JournalEntryDetail entry) => buildFinanceEntryPdf(
    letterhead: _letterhead(ref.read(appConfigNotifierProvider).config),
    detail: entry,
    prefs: ref.read(financeDocPrefsProvider),
  );

  /// تسجيل الطباعة/التصدير لا يُفشل الإجراء: المستخدم أخذ مستنده بالفعل
  /// Logging a print/export never fails the action: the user already has their document.
  void _log(FinanceActivity action) {
    ref
        .read(financeRepositoryProvider)
        .logEntryActivity(widget.entryKey, action)
        .catchError((Object _) {});
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}
