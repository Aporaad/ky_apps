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
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/sales_invoice_detail_model.dart';
import '../../data/models/sales_invoice_summary_model.dart';
import '../../data/models/sales_parse.dart';
import '../providers/sales_providers.dart';
import '../utils/sales_invoice_pdf_builder.dart';
import '../widgets/sales_items_table.dart';
import '../widgets/sales_section_card.dart';

/// شاشة استعراض فاتورة مبيعات — رسمية مرتبة داخل `ReportZoomView` مع الطباعة والتصدير.
/// The sales-invoice view — a formal, ordered sheet inside ReportZoomView with print/export.
class SalesInvoiceViewScreen extends ConsumerStatefulWidget {
  final SalesBillKey billKey;

  const SalesInvoiceViewScreen({super.key, required this.billKey});

  @override
  ConsumerState<SalesInvoiceViewScreen> createState() =>
      _SalesInvoiceViewScreenState();
}

class _SalesInvoiceViewScreenState extends ConsumerState<SalesInvoiceViewScreen> {
  bool _busy = false;

  ReportLetterheadInfo _letterhead() =>
      ReportLetterheadInfo.fromConfig(ref.read(appConfigNotifierProvider).config);

  String? _printedBy() {
    final user = ref.read(authNotifierProvider).user;
    if (user == null) return null;
    return user.nameAr ?? user.nameEn ?? user.username;
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(salesInvoiceDetailProvider(widget.billKey));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _buildAppBar(async),
      body: async.when(
        loading: () => const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 14),
              Text('جارٍ تحميل فاتورة المبيعات...',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
            ],
          ),
        ),
        error: (error, _) => _buildError(),
        data: _buildBody,
      ),
    );
  }

  AppBar _buildAppBar(AsyncValue<SalesInvoiceDetail> async) {
    final detail = async.value;

    return AppBar(
      backgroundColor: Colors.white,
      elevation: 1,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
        onPressed: () => Navigator.pop(context),
      ),
      title: Row(
        children: [
          const Icon(Icons.receipt_long_rounded, size: 21, color: AppColors.warning),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              detail == null
                  ? 'فاتورة مبيعات'
                  : 'فاتورة مبيعات ${detail.titleLabel}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
      actions: [
        PermissionGate(
          code: Perm.salesPrint,
          child: IconButton(
            onPressed: detail == null || _busy
                ? null
                : () => _print(detail),
            icon: const Icon(Icons.print_rounded, size: 21),
            tooltip: 'طباعة',
          ),
        ),
        PermissionGate(
          code: Perm.salesExport,
          child: IconButton(
            onPressed: detail == null || _busy
                ? null
                : () => _export(detail),
            icon: const Icon(Icons.picture_as_pdf_rounded, size: 21),
            tooltip: 'تصدير PDF',
          ),
        ),
        IconButton(
          onPressed: () => ref.invalidate(salesInvoiceDetailProvider(widget.billKey)),
          icon: const Icon(Icons.refresh_rounded, size: 21),
          tooltip: 'تحديث',
        ),
      ],
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded, size: 54, color: AppColors.error),
            const SizedBox(height: 14),
            Text('تعذّر تحميل فاتورة المبيعات',
                style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => ref.invalidate(salesInvoiceDetailProvider(widget.billKey)),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('إعادة المحاولة'),
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary, foregroundColor: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(SalesInvoiceDetail detail) {
    final rows = [
      for (final line in detail.lines)
        [
          '${line.sanfNo ?? line.seq ?? ''}',
          line.name,
          line.qtyLabel,
          line.priceLabel,
          salesNumber(line.discount),
          line.totalLabel,
        ],
    ];
  
    final status = detail.paymentStatus;
    final note = detail.note?.trim();
    final hasNote = note != null && note.isNotEmpty;

    return ReportZoomView(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _letterheadHeader(detail),
            const SizedBox(height: 6),
            SalesSectionCard(
              title: 'بيانات الفاتورة',
              icon: Icons.description_outlined,
              child: SalesInfoGrid(
                columns: 3,
                items: [
                  // «البيان» و«أدخلها» في سطر أخير مستقل داخل قسم التفاصيل — لا أول الحقول.
                  // لا تكرار لرقم الفاتورة/التاريخ/النوع (في الترويسة)، ولا فرع ولا عدد سطور.
                  // «البيان» and «أدخلها» occupy the section's LAST row, never its first.
                  // No repeats of number/date/type, no branch, no line count.
                  SalesInfoItem('الرقم اليدوي', detail.manualBillNo?.toString() ?? '—', section: 'تفاصيل الفاتورة'),
                  SalesInfoItem('طريقة الدفع', detail.paymentLabel),
                  SalesInfoItem('العملة', detail.currencyLabel),
                  if (status != null) SalesInfoItem('حالة السداد', status.label),
                  if (hasNote) SalesInfoItem('البيان', note, startsRow: true, flex: 3, wrap: true),
                  SalesInfoItem(
                    'أدخلها',
                    detail.createdByName ?? '—',
                    startsRow: !hasNote,
                    flex: hasNote ? 1 : 3,
                  ),
                  // النقدي: لا اسم عميل ولا عبارة «مبيعات نقدية»، بل الحساب المالي
                  // (الصندوق/البنك) الذي قبض فعلاً. الآجل: اسم العميل وحسابه.
                  // Cash: no customer line — the actual cash box/bank account. Credit: the
                  // customer and their ledger.
                  if (detail.billType == 1)
                    SalesInfoItem('الحساب المالي', detail.accountLabel, emphasize: true, section: 'بيانات الدفع')
                  else ...[
                    SalesInfoItem('اسم العميل', detail.custName.isEmpty ? 'عميل غير مسمّى' : detail.custName, emphasize: true, section: 'بيانات العميل'),
                    SalesInfoItem('الحساب المالي', detail.accountLabel),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 6),
            SalesSectionCard(
              title: 'الأصناف (${detail.lines.length})',
              icon: Icons.list_alt_rounded,
              child: SalesDataTable(
                columns: const ['رقم الصنف', 'الصنف', 'الكمية', 'السعر', 'الخصم', 'الإجمالي'],
                rows: rows,
                rightAlign: const [false, true, false, false, false, false],
                // كل الأعمدة على الشاشة دائماً: الاسم أعرض والأرقام متقاربة.
                // All columns on screen always: names wider, numbers close in size.
                flexes: const [0.9, 3.6, 1.1, 1.3, 1.1, 1.4],
              ),
            ),
            const SizedBox(height: 6),
            SalesSectionCard(
              title: 'الخلاصة',
              icon: Icons.payments_outlined,
              trailing: status != null
                  ? SalesChip(
                      label: status.label,
                      color: salesStatusColor(status),
                    )
                  : null,
              child: SalesTotalsGrid(
                items: [
                  SalesInfoItem('الإجمالي', salesNumber(detail.total)),
                  SalesInfoItem('الخصم', salesNumber(detail.discount)),
                  SalesInfoItem('الصافي', salesNumber(detail.net), emphasize: true),
                  SalesInfoItem('المدفوع', salesNumber(detail.amountPaid)),
                  SalesInfoItem('المتبقي', salesNumber(detail.remaining), emphasize: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _letterheadHeader(SalesInvoiceDetail detail) {
    // شريط تعريف المستند: نوعه وتاريخه وفرعه تحت العنوان مباشرة بشكل مضغوط وأنيق.
    // The document identity strip: type, date and branch right under the title.
    final typeLabel = detail.billTypeLabel;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primary, AppColors.accent],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _letterhead().companyName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold),
                ),
              ),
              Text(
                'فاتورة مبيعات ${detail.titleLabel}',
                style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600),
              ),
            ],
          ),
          if (typeLabel != null || detail.date != null) ...[
            const SizedBox(height: 5),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                if (typeLabel != null) _headerTag(typeLabel, Icons.receipt_outlined),
                if (detail.date != null)
                  _headerTag('التاريخ: ${detail.date}', Icons.event_outlined),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// شارة صغيرة على الترويسة الملوّنة — حدود بيضاء شفافة فوق التدرّج.
  /// A small tag on the colored header — translucent white borders over the gradient.
  Widget _headerTag(String label, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: Colors.white),
          const SizedBox(width: 4),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<Uint8List> _buildPdf(SalesInvoiceDetail detail) => buildSalesInvoicePdf(
        letterhead: _letterhead(),
        detail: detail,
        printedBy: _printedBy(),
      );

  Future<void> _print(SalesInvoiceDetail detail) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _buildPdf(detail);
      await Printing.layoutPdf(onLayout: (_) async => bytes);
      ref
          .read(salesRepositoryProvider)
          .recordInvoiceActivity(widget.billKey.billNo, widget.billKey.year,
              action: 'print');
    } catch (_) {
      _showMessage('تعذّرت الطباعة — تحقّق من إعدادات الطابعة');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export(SalesInvoiceDetail detail) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _buildPdf(detail);
      await Printing.sharePdf(
        bytes: bytes,
        filename:
            'sales-invoice-${detail.billNo}-${detail.year}.pdf',
      );
      ref
          .read(salesRepositoryProvider)
          .recordInvoiceActivity(widget.billKey.billNo, widget.billKey.year,
              action: 'export');
    } catch (_) {
      _showMessage('تعذّر تصدير الملف');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }
}
