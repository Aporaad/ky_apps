import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/widgets/report_zoom_view.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../../app_config/presentation/providers/app_config_notifier.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../../customers/presentation/screens/customer_statement_screen.dart';
import '../../../finance/data/models/finance_document_key.dart';
import '../../../finance/presentation/providers/finance_doc_prefs_provider.dart';
import '../../../finance/presentation/providers/finance_providers.dart';
import '../../../finance/presentation/screens/finance_links.dart';
import '../../../finance/presentation/utils/entry_pdf_builder.dart';
import '../../data/models/cutting_bill_detail_model.dart';
import '../../data/models/cutting_bill_summary_model.dart';
import '../../data/repositories/tailoring_repository.dart';
import '../providers/tailoring_providers.dart';
import '../utils/cutting_bill_official_receipt_pdf_builder.dart';
import '../utils/cutting_bill_thermal_receipt_pdf_builder.dart';
import '../utils/cutting_bill_pdf_builder.dart';
import '../widgets/bill_customer_card.dart';
import '../widgets/bill_header_card.dart';
import '../widgets/bill_payment_card.dart';
import '../widgets/model_fabrics_table.dart';
import '../widgets/model_measurements_grid.dart';
import '../widgets/model_movements_table.dart';
import '../widgets/model_selector_strip.dart';
import '../widgets/model_specs_panel.dart';
import '../widgets/tailoring_section_card.dart';
import 'cutting_bill_edit_screen.dart';
import 'cutting_bill_progress_screen.dart';

/// شاشة استعراض فاتورة التفصيل — الهدف الأساسي من القسم
/// The cutting-bill view screen — the section's primary target.
///
/// الأقسام الثمانية بالترتيب المطلوب: بيانات الفاتورة والطلب · بيانات العميل · تفاصيل الدفع
/// · الموديلات والمستفيدون · المقاسات · المواصفات · الأقمشة · سجل الحركة؛ واختيار الموديل
/// يقود الأقسام من الرابع إلى الثامن.
/// The eight sections in the required order: invoice/order data, customer, payment, models,
/// measurements, specs, fabrics, movement log; the model choice drives sections four to eight.
///
/// المحتوى كله داخل `ReportZoomView` (تكبير بالإصبع وبالأزرار مع نسبة ظاهرة) كما في كل
/// شاشات التقارير بالتطبيق.
/// Everything sits inside `ReportZoomView` (pinch and button zoom with a live percentage),
/// exactly like every other report screen in the app.
class CuttingBillViewScreen extends ConsumerStatefulWidget {
  /// هوية الفاتورة المركّبة (رقم، سنة) — لا الرقم وحده
  /// The composite bill identity (number, year) — never the number alone.
  final CuttingBillKey billKey;

  const CuttingBillViewScreen({super.key, required this.billKey});

  @override
  ConsumerState<CuttingBillViewScreen> createState() =>
      _CuttingBillViewScreenState();
}

class _CuttingBillViewScreenState extends ConsumerState<CuttingBillViewScreen> {
  /// الموديل المختار — صفر يعني الأول
  /// The selected model — zero means the first.
  int _selectedModel = 0;

  /// القماش المختار (OHDID) — سجل الحركة يخصّ القماش لا الموديل
  /// The selected fabric (OHDID) — the movement log belongs to the fabric, not the model.
  int? _selectedFabricOhd;

  /// منع الضغط المزدوج على أزرار الطباعة أثناء بناء الملف
  /// Guards against a double press on the print buttons while the file is built.
  bool _busy = false;

  /// إلغاء طلب القيد عند مغادرة الشاشة أثناء بناء PDF.
  /// Cancels the entry request when leaving the screen while its PDF is built.
  final CancelToken _cancel = CancelToken();

  @override
  void dispose() {
    _cancel.cancel();
    super.dispose();
  }

  ReportLetterheadInfo _letterhead() => ReportLetterheadInfo.fromConfig(
    ref.read(appConfigNotifierProvider).config,
  );

  /// اسم من طبع — عبر `displayName` لا الحقل الخام: `nameAr` يصل بايتات Windows-1256 من
  /// أوراكل، وطباعته كما هي تخرج في PDF رموزاً أعجمية بدل الاسم.
  /// The printer's name goes through `displayName`, never the raw field: `nameAr` arrives as
  /// Windows-1256 bytes from Oracle, and printing it untouched puts mojibake in the PDF.
  String? _printedBy() {
    final user = ref.read(authNotifierProvider).user;
    if (user == null) return null;
    return user.displayName;
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(cuttingBillDetailProvider(widget.billKey));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _buildAppBar(async),
      body: async.when(
        loading:
            () => const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 14),
                  Text(
                    'جارٍ تحميل فاتورة التفصيل...',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                  ),
                ],
              ),
            ),
        error: (error, _) => _buildError(error),
        data: _buildBody,
      ),
    );
  }

  AppBar _buildAppBar(AsyncValue<CuttingBillDetail> async) {
    final detail = async.value;
    final entryNo = detail?.payment?.entryNo;
    final hasEntry = entryNo != null && entryNo > 0;
    final canViewEntry = ref.watch(
      authNotifierProvider.select((auth) => auth.can(Perm.journalView)),
    );
    final canPrintEntry =
        canViewEntry &&
        ref.watch(
          authNotifierProvider.select((auth) => auth.can(Perm.journalPrint)),
        );
    final canExportEntry =
        canViewEntry &&
        ref.watch(
          authNotifierProvider.select((auth) => auth.can(Perm.journalExport)),
        );
    final canCashierPrint = ref.watch(
      authNotifierProvider.select(
        (auth) => auth.can(Perm.tailoringCashierPrint),
      ),
    );

    List<CuttingBillPdfTemplate> templatesFor({required bool print}) {
      return CuttingBillPdfTemplate.values.where((template) {
        // قالبا الكاشير للطباعة وحدها — لا تصدير لهما
        // Both cashier templates are print-only — never exported.
        if (template == CuttingBillPdfTemplate.thermal80 ||
            template == CuttingBillPdfTemplate.thermal58) {
          return false;
        }
        return template != CuttingBillPdfTemplate.invoiceEntry ||
            (hasEntry && (print ? canPrintEntry : canExportEntry));
      }).toList();
    }

    return AppBar(
      backgroundColor: Colors.white,
      elevation: 1,
      scrolledUnderElevation: 2,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
        onPressed: () => Navigator.pop(context),
      ),
      title: Row(
        children: [
          const Icon(
            Icons.receipt_long_rounded,
            color: Color(0xFFD97706),
            size: 21,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  detail == null
                      ? 'فاتورة تفصيل'
                      : 'فاتورة تفصيل ${detail.header.referenceLabel}',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  detail == null
                      ? widget.billKey.id
                      : tailoringHeaderSubtitle(detail),
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textMuted,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        // تعديل الفاتورة عبر نموذج الإنشاء نفسه، والصلاحية تحجب الزر تماماً.
        // Edit through the shared creation form; the grant hides the button entirely.
        PermissionGate(
          code: Perm.tailoringUpdate,
          child: IconButton(
            onPressed: detail == null || _busy ? null : () => _openEdit(),
            icon: const Icon(Icons.edit_outlined, size: 19),
            tooltip: 'تعديل الفاتورة',
          ),
        ),
        // الفلترة/المعلومات: فتح شاشة المتابعة لنفس الفاتورة
        // Filter/info: open the same bill's progress screen.
        PermissionGate(
          code: Perm.tailoringProgress,
          child: IconButton(
            onPressed:
                detail == null
                    ? null
                    : () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder:
                            (_) => CuttingBillProgressScreen(
                              billKey: widget.billKey,
                            ),
                      ),
                    ),
            icon: const Icon(Icons.timeline_rounded, size: 21),
            tooltip: 'متابعة سير الفاتورة',
          ),
        ),
        // خيارات الطباعة: التفصيلي والرسمي، وقيد الفاتورة لمن يملك صلاحية القيود.
        // Print choices: detailed, official, and the invoice entry for journal grant holders.
        PermissionGate(
          code: Perm.tailoringPrint,
          child: PopupMenuButton<CuttingBillPdfTemplate>(
            enabled: detail != null && !_busy,
            tooltip: 'طباعة',
            icon: const Icon(Icons.print_rounded, size: 21),
            itemBuilder:
                (context) => [
                  for (final template in templatesFor(print: true))
                    PopupMenuItem(value: template, child: Text(template.label)),
                ],
            onSelected: (template) {
              if (detail != null) _print(detail, template);
            },
          ),
        ),
        PermissionGate(
          code: Perm.tailoringExport,
          child: PopupMenuButton<CuttingBillPdfTemplate>(
            enabled: detail != null && !_busy,
            tooltip: 'تصدير PDF',
            icon: const Icon(Icons.picture_as_pdf_rounded, size: 21),
            itemBuilder:
                (context) => [
                  for (final template in templatesFor(print: false))
                    PopupMenuItem(value: template, child: Text(template.label)),
                ],
            onSelected: (template) {
              if (detail != null) _export(detail, template);
            },
          ),
        ),
        if (canCashierPrint)
          PopupMenuButton<CuttingBillPdfTemplate>(
            enabled: detail != null && !_busy,
            tooltip: 'طباعة الكاشير',
            icon: const Icon(Icons.receipt_long_outlined, size: 21),
            itemBuilder:
                (context) => [
                  for (final template in [
                    CuttingBillPdfTemplate.thermal80,
                    CuttingBillPdfTemplate.thermal58,
                  ])
                    PopupMenuItem(value: template, child: Text(template.label)),
                ],
            onSelected: (template) {
              if (detail != null) _print(detail, template);
            },
          ),
        IconButton(
          onPressed:
              () => ref.invalidate(cuttingBillDetailProvider(widget.billKey)),
          icon: const Icon(Icons.refresh_rounded, size: 21),
          tooltip: 'تحديث',
        ),
      ],
    );
  }

  Widget _buildError(Object error) {
    final isNotFound = error is TailoringException && error.notFoundInView;
    final message =
        error is TailoringException
            ? error.displayMessage
            : 'تعذّر تحميل فاتورة التفصيل';

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isNotFound
                  ? Icons.playlist_remove_rounded
                  : Icons.wifi_off_rounded,
              size: 54,
              color: isNotFound ? AppColors.textMuted : AppColors.error,
            ),
            const SizedBox(height: 14),
            Text(
              isNotFound ? 'الفاتورة غير متاحة للعرض' : 'تعذّر تحميل الفاتورة',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isNotFound
                  ? 'هذه الفاتورة ليست ضمن الفواتير المُسندة إلى قصّاص وخيّاط، وهي الفواتير '
                      'التي يعرضها مصدر البيانات. الرقم قد يكون صحيحاً لكن الفاتورة خارج نطاق العرض.'
                  : message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed:
                  () =>
                      ref.invalidate(cuttingBillDetailProvider(widget.billKey)),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('إعادة المحاولة'),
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

  Widget _buildBody(CuttingBillDetail detail) {
    // اختيار الموديل محروس: الفاتورة قد تُحدَّث ويقلّ عدد الموديلات
    // The selection is guarded: a refresh can leave fewer models than the index.
    final modelIndex =
        detail.models.isEmpty
            ? 0
            : _selectedModel.clamp(0, detail.models.length - 1);
    final model = detail.models.isEmpty ? null : detail.models[modelIndex];

    // القماش المختار: يبقى ما دام ضمن الموديل، وإلا يُعرض أول قماش بدل سجل فارغ
    // The selected fabric: kept while it belongs to the model, otherwise the first fabric is
    // shown instead of an empty log.
    final selectedFabric =
        model == null || model.pieces.isEmpty
            ? null
            : model.pieces.firstWhere(
              (p) => p.ohdId != null && p.ohdId == _selectedFabricOhd,
              orElse: () => model.pieces.first,
            );

    // ── الأقسام كما تُعرض، ثم تُرتَّب حسب العرض المتاح ───────────────────────
    // The sections as they are rendered, then laid out according to the width on offer.

    // 1 · بيانات الفاتورة والطلب
    final headerCard = BillHeaderCard(header: detail.header);
    // 2 · بيانات العميل — النقر على الاسم يفتح كشف حسابه لمن يملك الصلاحية
    // Customer data — tapping the name opens his statement, granted users only.
    final customerCard = BillCustomerCard(
      header: detail.header,
      onStatementTap:
          ref.watch(
                authNotifierProvider.select(
                  (a) => a.can(Perm.customersStatement),
                ),
              )
              ? () => _openCustomerStatement(detail.header)
              : null,
    );
    // 3 · تفاصيل الدفع — الصلاحية تُغلّف البطاقة، والخادم يحجبها أصلاً
    // The gate wraps the card and the server blocks it anyway — both layers.
    final canViewEntry = ref.watch(
      authNotifierProvider.select((auth) => auth.can(Perm.journalView)),
    );
    final entryNo = detail.payment?.entryNo;
    final paymentCard = PermissionGate(
      code: Perm.tailoringPaymentsView,
      child: BillPaymentCard(
        payment: detail.payment,
        onEntryTap:
            canViewEntry && entryNo != null && entryNo > 0
                ? () => _openEntry(entryNo)
                : null,
      ),
    );
    // 4 · الموديلات والمستفيدون
    final modelsCard = TailoringSectionCard(
      title: 'الموديلات والمستفيدون',
      icon: Icons.checkroom_rounded,
      trailing: TailoringChip(
        label: '${detail.models.length} موديل · ${detail.piecesCount} قطعة',
        color: AppColors.primary,
      ),
      child: ModelSelectorStrip(
        models: detail.models,
        selectedIndex: modelIndex,
        // اسم العميل الأصلي بديلاً عن المستفيد الفارغ (الموديل للعميل نفسه)
        // The original customer name replaces an empty beneficiary (the model is his own).
        customerName: detail.header.custName,
        // تغيير الموديل يعيد اختيار القماش إلى أوله
        // Switching the model resets the fabric choice to its first fabric.
        onSelected:
            (i) => setState(() {
              _selectedModel = i;
              _selectedFabricOhd = null;
            }),
      ),
    );

    // 7 · الأقمشة — قائمة قابلة للتحديد (الاختيار يقود سجل الحركة)
    // The fabrics — a selectable list (the choice drives the movement log).
    final fabricsCard =
        model == null
            ? null
            : ModelFabricsTable(
              model: model,
              selectedOhdId: selectedFabric?.ohdId,
              onSelected: (id) => setState(() => _selectedFabricOhd = id),
            );

    // 8 · سجل حركة القماش المختار فقط — قابل للطيّ بزر إخفاء/إظهار في نهاية العنوان
    // The selected fabric's movement log only — collapsible via a hide/show button in the title.
    final movementsCard =
        model == null
            ? null
            : ModelMovementsTable(
              model: model,
              billNo: detail.header.billNo,
              year: detail.header.year,
              ohdId: selectedFabric?.ohdId,
              collapsible: true,
              fabricName:
                  selectedFabric == null
                      ? null
                      : '${selectedFabric.clothName ?? 'قماش'} · ${selectedFabric.ohdId ?? '—'}',
            );

    return ReportZoomView(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 14),
        child: LayoutBuilder(
          builder: (ctx, constraints) {
            // العتبة 980: على الحاسب تُصفّ الأقسام في صفوف أفقية، وعلى الجوال عمود واحد
            // The 980 threshold: rows on desktop, a single column on a phone.
            final wide = constraints.maxWidth >= 980;
            const gap = SizedBox(height: 6);

            if (!wide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  headerCard,
                  gap,
                  customerCard,
                  gap,
                  paymentCard,
                  gap,
                  modelsCard,
                  if (model != null) ...[
                    gap,
                    ModelMeasurementsGrid(
                      model: model,
                      labels: detail.measureLabels,
                    ),
                    gap,
                    ModelSpecsPanel(model: model),
                    gap,
                    fabricsCard!,
                    gap,
                    movementsCard!,
                  ],
                ],
              );
            }

            // العريض: الأقسام 1–4 بعرض الصف كاملاً فيصطفّ كل قسم في سطر واحد منضبط، ثم
            // المقاسات والمواصفات جنباً إلى جنب، ثم الأقمشة والحركة (كلتاهما جدول بصفوف).
            // On wide screens sections 1–4 take the full row so each fits one tidy line, then
            // measurements and specs share a row, then the fabrics and movement tables.
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                headerCard,
                gap,
                customerCard,
                gap,
                paymentCard,
                gap,
                modelsCard,
                if (model != null) ...[
                  gap,
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 5,
                        child: ModelMeasurementsGrid(
                          model: model,
                          labels: detail.measureLabels,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(flex: 7, child: ModelSpecsPanel(model: model)),
                    ],
                  ),
                  gap,
                  fabricsCard!,
                  gap,
                  movementsCard!,
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  /// فتح نموذج تعديل الفاتورة ثم تحديث العرض عند العودة.
  /// Open the invoice edit form, then refresh the view on return.
  Future<void> _openEdit() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CuttingBillEditScreen(billKey: widget.billKey),
      ),
    );
    if (mounted) {
      ref.invalidate(cuttingBillDetailProvider(widget.billKey));
    }
  }

  /// بناء الملف بالقالب المختار: التفصيلي، الرسمي، أو قيد الفاتورة من محرّك القيود نفسه.
  /// Build the chosen file: detailed, official, or the invoice entry through the shared journal engine.
  Future<Uint8List> _buildPdf(
    CuttingBillDetail detail,
    CuttingBillPdfTemplate template,
  ) async {
    switch (template) {
      case CuttingBillPdfTemplate.detailed:
        return buildCuttingBillPdf(
          letterhead: _letterhead(),
          detail: detail,
          printedBy: _printedBy(),
        );
      case CuttingBillPdfTemplate.officialReceipt:
        return buildCuttingBillOfficialReceiptPdf(
          detail: detail,
          printedBy: _printedBy(),
        );
      case CuttingBillPdfTemplate.thermal80:
        return buildCuttingBillThermalReceiptPdf(
          data: ThermalReceiptData.fromDetail(
            detail: detail,
            letterhead: _letterhead(),
            employeeName: _printedBy(),
          ),
          size: ThermalPaperSize.mm80,
        );
      case CuttingBillPdfTemplate.thermal58:
        return buildCuttingBillThermalReceiptPdf(
          data: ThermalReceiptData.fromDetail(
            detail: detail,
            letterhead: _letterhead(),
            employeeName: _printedBy(),
          ),
          size: ThermalPaperSize.mm58,
        );
      case CuttingBillPdfTemplate.invoiceEntry:
        final entryNo = detail.payment?.entryNo;
        if (entryNo == null || entryNo <= 0) {
          throw const TailoringException('لا يوجد قيد مرتبط بهذه الفاتورة');
        }
        final entry = await ref.read(financeRepositoryProvider).fetchEntry((
          status: EntryStatus.posted,
          entryNo: entryNo,
        ), cancelToken: _cancel);
        return buildFinanceEntryPdf(
          letterhead: _letterhead(),
          detail: entry,
          prefs: ref.read(financeDocPrefsProvider),
        );
    }
  }

  /// فتح القيد المرحل المرتبط بالفاتورة عبر نفس طبقة تنقّل القيود والسندات
  /// Open the bill's posted entry through the shared entries & vouchers navigation layer.
  void _openEntry(int entryNo) {
    openEntryView(context, (status: EntryStatus.posted, entryNo: entryNo));
  }

  /// فتح كشف حساب العميل من اسم الفاتورة — الشاشة موجودة أصلاً وتقرأ من `/customers/{no}/statement`
  /// Open the customer's statement from the bill's name — the screen already exists and reads
  /// `/customers/{no}/statement`; only the identity is handed to it.
  void _openCustomerStatement(CuttingBillHeader header) {
    final custNo = header.custNo;

    // بلا رقم عميل لا يوجد كشف حساب: لا تُفتح شاشة فارغة ولا يُختلق رقم
    // Without a customer number there is no statement: no blank screen, no invented number.
    if (custNo == null || custNo <= 0) {
      _showMessage('لا رقم عميل لهذه الفاتورة، فلا كشف حساب');
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder:
            (_) => CustomerStatementScreen(
              custNo: custNo,
              custName: header.custName.isEmpty ? null : header.custName,
              accNo: header.accNo,
            ),
      ),
    );
  }

  Future<void> _print(
    CuttingBillDetail detail,
    CuttingBillPdfTemplate template,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _buildPdf(detail, template);
      await Printing.layoutPdf(onLayout: (_) async => bytes);
      _recordActivity('print');
    } on TailoringException catch (e) {
      _showMessage(e.displayMessage);
    } catch (_) {
      _showMessage('تعذّرت الطباعة — تحقّق من إعدادات الطابعة');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export(
    CuttingBillDetail detail,
    CuttingBillPdfTemplate template,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _buildPdf(detail, template);
      await Printing.sharePdf(
        bytes: bytes,
        // اسم الملف يحمل القالب: «رسمي» للقالب الجديد حتى لا يخلطه المستخدم مع القديم
        // The filename carries the template so the official one is never mistaken for the old.
        filename:
            'cutting-bill-${detail.header.billNo}-${detail.header.year}'
            '${_fileSuffix(template)}.pdf',
      );
      _recordActivity('export');
    } on TailoringException catch (e) {
      _showMessage(e.displayMessage);
    } catch (_) {
      _showMessage('تعذّر تصدير الملف');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// لاحقة اسم الملف تميّز القالب دون تغيير هوية الفاتورة المركّبة.
  /// The filename suffix identifies the template without changing the composite bill identity.
  String _fileSuffix(CuttingBillPdfTemplate template) => switch (template) {
    CuttingBillPdfTemplate.detailed => '',
    CuttingBillPdfTemplate.officialReceipt => '-official',
    CuttingBillPdfTemplate.invoiceEntry => '-entry',
    CuttingBillPdfTemplate.thermal80 => '-thermal-80',
    CuttingBillPdfTemplate.thermal58 => '-thermal-58',
  };

  /// تسجيل حدث الطباعة/التصدير — بلا انتظار ولا يُفشل الإجراء
  /// Record the print/export event — not awaited, never failing the action.
  void _recordActivity(String action) {
    ref
        .read(tailoringRepositoryProvider)
        .recordActivity(
          widget.billKey.billNo,
          widget.billKey.year,
          action: action,
        );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

/// سطر تحت العنوان: العميل ثم الحالة
/// The subtitle line: customer, then the stage.
String tailoringHeaderSubtitle(CuttingBillDetail detail) {
  final customer =
      detail.header.custName.isEmpty
          ? 'عميل غير مسمّى'
          : detail.header.custName;
  final stage =
      detail.header.ordsName ??
      (detail.header.handingDone ? 'تم التسليم' : 'قيد التنفيذ');
  return '$customer · $stage';
}
