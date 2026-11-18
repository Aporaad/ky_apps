import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../../../core/widgets/report_a4_sheet.dart';
import '../../../../core/widgets/report_letterhead_branding.dart';
import '../../../../core/widgets/report_zoom_view.dart';
import '../../../app_config/data/models/app_config_model.dart';
import '../../../app_config/presentation/providers/app_config_notifier.dart';
import '../../data/models/finance_parse.dart';
import '../../data/models/voucher_model.dart';
import '../../data/repositories/finance_repository.dart';
import '../providers/finance_doc_prefs_provider.dart';
import '../providers/finance_providers.dart';
import '../utils/finance_document_tables.dart';
import '../utils/finance_excel_builder.dart';
import '../utils/finance_export.dart';
import '../utils/voucher_pdf_builder.dart';
import '../widgets/doc_customize_sheet.dart';
import '../widgets/entry_lines_table.dart';
import '../widgets/finance_document_view_parts.dart';
import 'voucher_form_screen.dart';

/// شاشة عرض السند بقالبين: «سند» كما يُطبع للعميل، و«قيد» كما يُقيَّد في الدفتر
/// The voucher view with two templates: the voucher as printed for the payee, and the entry as
/// recorded in the ledger.
///
/// ── القالبان يبقيان حيّين على الشاشة، والمستخدم يختار ما يطبعه أو يصدّره؛ الاختيار يُرسَل
///    مع سجل النشاط ليعرف المدقق بأي شكل خرج المستند.
/// ── Both templates stay live on screen and the user picks what gets printed or exported; the
///    choice travels with the activity log so an auditor knows which form the document took.
class VoucherViewScreen extends ConsumerStatefulWidget {
  final VoucherKey voucherKey;
  final FinanceDocumentTemplate initialTemplate;
  const VoucherViewScreen({
    super.key,
    required this.voucherKey,
    this.initialTemplate = FinanceDocumentTemplate.voucher,
  });

  @override
  ConsumerState<VoucherViewScreen> createState() => _VoucherViewScreenState();
}

class _VoucherViewScreenState extends ConsumerState<VoucherViewScreen> {
  late FinanceDocumentTemplate _template = widget.initialTemplate;
  bool _busy = false;

  String get _module => widget.voucherKey.direction.module;
  String get _title =>
      '${widget.voucherKey.direction.label} ${widget.voucherKey.source.label}';

  ReportLetterheadInfo _letterhead(AppConfigModel config) =>
      ReportLetterheadInfo.fromConfig(config);

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(voucherDetailProvider(widget.voucherKey));
    final config = ref.watch(appConfigNotifierProvider).config;
    final prefs = ref.watch(financeDocPrefsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('$_title ${widget.voucherKey.no}/${widget.voucherKey.year}'),
        actions: [
          detail.maybeWhen(
            data:
                (value) =>
                    value.summary.isEditable
                        ? PermissionGate(
                          code: '$_module.update',
                          child: IconButton(
                            tooltip: 'تعديل السند',
                            onPressed: _busy ? null : () => _edit(value),
                            icon: const Icon(Icons.edit_outlined),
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
                          () =>
                              ref.invalidate(voucherDetailProvider(widget.voucherKey)),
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
                        title: FinanceDocumentTitle(
                          _template == FinanceDocumentTemplate.entry
                              ? 'قيد $_title'
                              : _title,
                          subtitle:
                              'رقم ${widget.voucherKey.no} لسنة ${widget.voucherKey.year}',
                        ),
                        meta: FinanceInfoGrid(fields: _meta(voucher)),
                        body:
                            _template == FinanceDocumentTemplate.entry
                                ? _entryBody(voucher, prefs)
                                : _voucherBody(voucher, prefs),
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

  /// بيانات السند المشتركة بين القالبين
  /// The voucher identity fields shared by both templates.
  List<(String, String)> _meta(VoucherDetail detail) => [
    ('رقم السند', '${detail.summary.key.no}'),
    ('السنة', '${detail.summary.key.year}'),
    ('التاريخ', financeDisplayDate(detail.summary.date)),
    ('رقم القيد', '${detail.summary.entryNo}'),
    ('العملة', detail.summary.curName),
    ('سعر الصرف', financeNumber(detail.curPrice)),
  ];

  /// متن قالب السند
  /// The voucher template body.
  Widget _voucherBody(VoucherDetail detail, FinanceDocPrefs prefs) {
    final receipt = detail.summary.key.direction == VoucherDirection.receipt;
    final box = detail.box?.accName ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.border),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                receipt ? 'استلمنا من السيد / السادة' : 'صُرف إلى السيد / السادة',
                style: TextStyle(fontSize: 10, color: AppColors.textMuted),
              ),
              const SizedBox(height: 3),
              Text(
                '${detail.summary.accNo == null ? '' : '${detail.summary.accNo} — '}'
                '${detail.summary.accName.isEmpty ? '—' : detail.summary.accName}',
                softWrap: true,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (detail.summary.custNo != null) ...[
                const SizedBox(height: 3),
                Text(
                  'رقم العميل: ${detail.summary.custNo}',
                  style: const TextStyle(fontSize: 11),
                ),
              ],
              if (detail.telNo != null && detail.telNo!.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  'الهاتف: ${detail.telNo}',
                  style: const TextStyle(fontSize: 11),
                ),
              ],
              if (box.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  '${detail.summary.key.source == VoucherSource.bank ? 'البنك' : 'الصندوق'}: $box',
                  softWrap: true,
                  style: const TextStyle(fontSize: 11),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        FinanceWordsBox(words: detail.amountWords),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: .06),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.primary.withValues(alpha: .25)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('المبلغ', style: TextStyle(fontSize: 12)),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${financeNumber(detail.summary.amount)}'
                    '${detail.summary.curName.isEmpty ? '' : ' ${detail.summary.curName}'}',
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (detail.lines.isNotEmpty)
          FinanceDataTable(
            data: FinanceDocumentTable.voucher(
              detail.lines,
              subDetails: prefs.showSubDetails,
            ),
            fontSize: prefs.fontSize,
          ),
        if (detail.summary.key.source == VoucherSource.bank) ...[
          const SizedBox(height: 10),
          FinanceInfoGrid(fields: [
            ('البنك', detail.summary.bankName ?? '—'),
            ('رقم الحوالة / الشيك', detail.summary.cheqNo ?? '—'),
            ('تاريخ الشيك', financeDisplayDate(detail.cheqDate)),
            ('نوع الشيك', detail.cheqType == 2 ? 'شيك' : 'حوالة / إشعار'),
            ('الاسم في الشيك', detail.nameInCheq ?? '—'),
          ]),
        ],
      ],
    );
  }

  /// متن قالب القيد: نفس جدول القيد المرحل
  /// The entry template body: the posted entry's own table.
  Widget _entryBody(VoucherDetail detail, FinanceDocPrefs prefs) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      EntryLinesTable(lines: detail.entryLines, prefs: prefs),
      const SizedBox(height: 10),
      FinanceTotalsStrip(
        debit: detail.totals.debit,
        credit: detail.totals.credit,
      ),
      const SizedBox(height: 10),
      FinanceWordsBox(words: detail.amountWords, label: 'مبلغ السند كتابةً'),
      const SizedBox(height: 10),
      FinanceAuditLine(audit: detail.audit),
    ],
  );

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
                ? 'هذا السند صادر من فاتورة أو كرت تفصيل — يُدار من مصدره'
                : 'بنية السند لا تسمح بالتعديل — للعرض فقط',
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
        builder:
            (_) => VoucherFormScreen(
              direction: voucher.summary.key.direction,
              source: voucher.summary.key.source,
              existing: widget.voucherKey,
            ),
      ),
    );
    if (saved == true && mounted) {
      ref.invalidate(voucherDetailProvider(widget.voucherKey));
      ref.invalidate(vouchersProvider);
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
            'voucher-${widget.voucherKey.no}-${widget.voucherKey.year}-'
            '${FinanceExporter.stamp()}.pdf',
        subject: '$_title ${widget.voucherKey.no}/${widget.voucherKey.year}',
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
            'voucher-${widget.voucherKey.no}-${widget.voucherKey.year}-'
            '${FinanceExporter.stamp()}.xlsx',
        subject: '$_title ${widget.voucherKey.no}/${widget.voucherKey.year}',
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
        .logVoucherActivity(widget.voucherKey, action, _template)
        .catchError((Object _) {});
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}
