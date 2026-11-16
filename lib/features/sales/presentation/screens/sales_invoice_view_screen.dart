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
                  : 'فاتورة مبيعات ${detail.referenceLabel}',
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
          '${line.seq ?? ''}',
          line.name,
          line.qtyLabel,
          line.priceLabel,
          salesNumber(line.discount),
          line.totalLabel,
        ],
    ];

    final status = detail.paymentStatus;

    return ReportZoomView(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _letterheadHeader(detail),
            const SizedBox(height: 8),
            SalesSectionCard(
              title: 'بيانات الفاتورة',
              icon: Icons.description_outlined,
              child: Column(
                children: [
                  SalesInfoRow(label: 'رقم الفاتورة', value: detail.referenceLabel),
                  SalesInfoRow(
                      label: 'الرقم اليدوي',
                      value: detail.manualBillNo?.toString() ?? '—'),
                  SalesInfoRow(label: 'التاريخ', value: detail.date ?? '—'),
                  if (detail.paymentMethod != null)
                    SalesInfoRow(label: 'نوع السداد', value: detail.paymentMethod!),
                  if (detail.branchNo != null)
                    SalesInfoRow(label: 'الفرع', value: '${detail.branchNo}'),
                  if (detail.storeNo != null)
                    SalesInfoRow(label: 'المخزن', value: '${detail.storeNo}'),
                  SalesInfoRow(label: 'العملة', value: detail.currencyLabel),
                  if (detail.note != null)
                    SalesInfoRow(label: 'البيان', value: detail.note!),
                ],
              ),
            ),
            const SizedBox(height: 8),
            SalesSectionCard(
              title: 'بيانات العميل',
              icon: Icons.person_outline_rounded,
              child: Column(
                children: [
                  SalesInfoRow(
                      label: 'العميل',
                      value: detail.custName.isEmpty ? '—' : detail.custName),
                  SalesInfoRow(
                      label: 'رقم العميل', value: detail.custNo?.toString() ?? '—'),
                  if (detail.telNo1 != null)
                    SalesInfoRow(label: 'الهاتف', value: detail.telNo1!),
                  if (detail.address != null)
                    SalesInfoRow(label: 'العنوان', value: detail.address!),
                  if (detail.beneficiaryName != null)
                    SalesInfoRow(
                        label: 'المستفيد', value: detail.beneficiaryName!),
                  if (detail.createdByName != null)
                    SalesInfoRow(
                        label: 'أنشأها', value: detail.createdByName!),
                ],
              ),
            ),
            const SizedBox(height: 8),
            SalesSectionCard(
              title: 'الأصناف (${detail.lines.length})',
              icon: Icons.list_alt_rounded,
              child: SalesDataTable(
                columns: const ['م', 'الصنف', 'الكمية', 'السعر', 'الخصم', 'الإجمالي'],
                rows: rows,
                rightAlign: const [false, true, false, false, false, false],
              ),
            ),
            const SizedBox(height: 8),
            SalesSectionCard(
              title: 'المجاميع',
              icon: Icons.payments_outlined,
              trailing: status != null
                  ? SalesChip(
                      label: status.label,
                      color: salesStatusColor(status),
                    )
                  : null,
              child: Column(
                children: [
                  SalesInfoRow(label: 'الإجمالي', value: salesNumber(detail.total)),
                  SalesInfoRow(label: 'الخصم', value: salesNumber(detail.discount)),
                  SalesInfoRow(
                      label: 'الصافي',
                      value: salesNumber(detail.net),
                      emphasize: true),
                  SalesInfoRow(
                      label: 'المدفوع', value: salesNumber(detail.amountPaid)),
                  SalesInfoRow(
                      label: 'المتبقي',
                      value: salesNumber(detail.remaining),
                      emphasize: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _letterheadHeader(SalesInvoiceDetail detail) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primary, AppColors.accent],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _letterhead().companyName,
            maxLines: 2,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'فاتورة مبيعات رقم ${detail.referenceLabel}',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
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
