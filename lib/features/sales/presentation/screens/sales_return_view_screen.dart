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
import '../../data/models/sales_parse.dart';
import '../../data/models/sales_return_model.dart';
import '../providers/sales_providers.dart';
import '../utils/sales_return_pdf_builder.dart';
import '../widgets/sales_items_table.dart';
import '../widgets/sales_section_card.dart';

/// شاشة استعراض مردود مبيعات — رسمية مرتبة داخل `ReportZoomView` مع الطباعة والتصدير.
/// The sales-return view — a formal sheet inside ReportZoomView with print/export.
class SalesReturnViewScreen extends ConsumerStatefulWidget {
  final SalesReturnKey returnKey;

  const SalesReturnViewScreen({super.key, required this.returnKey});

  @override
  ConsumerState<SalesReturnViewScreen> createState() =>
      _SalesReturnViewScreenState();
}

class _SalesReturnViewScreenState extends ConsumerState<SalesReturnViewScreen> {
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
    final async = ref.watch(salesReturnDetailProvider(widget.returnKey));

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
              Text('جارٍ تحميل مردود المبيعات...',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
            ],
          ),
        ),
        error: (error, _) => _buildError(),
        data: _buildBody,
      ),
    );
  }

  AppBar _buildAppBar(AsyncValue<SalesReturnDetail> async) {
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
          const Icon(Icons.assignment_return_rounded, size: 21, color: AppColors.error),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              detail == null
                  ? 'مردود مبيعات'
                  : 'مردود مبيعات ${detail.referenceLabel}',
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
          code: Perm.salesReturnsPrint,
          child: IconButton(
            onPressed: detail == null || _busy ? null : () => _print(detail),
            icon: const Icon(Icons.print_rounded, size: 21),
            tooltip: 'طباعة',
          ),
        ),
        PermissionGate(
          code: Perm.salesReturnsExport,
          child: IconButton(
            onPressed: detail == null || _busy ? null : () => _export(detail),
            icon: const Icon(Icons.picture_as_pdf_rounded, size: 21),
            tooltip: 'تصدير PDF',
          ),
        ),
        IconButton(
          onPressed: () => ref.invalidate(salesReturnDetailProvider(widget.returnKey)),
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
            Text('تعذّر تحميل مردود المبيعات',
                style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => ref.invalidate(salesReturnDetailProvider(widget.returnKey)),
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

  Widget _buildBody(SalesReturnDetail detail) {
    final rows = [
      for (final line in detail.lines)
        [
          '${line.sanfNo ?? line.seq ?? ''}',
          line.name,
          line.qtyLabel,
          salesNumber(line.price),
          line.totalLabel,
        ],
    ];

    final typeLabel = detail.billTypeLabel;

    return ReportZoomView(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _letterheadHeader(detail),
            const SizedBox(height: 6),
            SalesSectionCard(
              title: 'بيانات المردود',
              icon: Icons.assignment_return_outlined,
              accent: AppColors.error,
              child: SalesInfoGrid(
                columns: 3,
                items: [
                  // نفس توزيع مولّد PDF: المردود (مع أصله) ثم العميل
                  // The very grouping the PDF builder applies: the return (with its origin),
                  // then the customer.
                  SalesInfoItem('رقم المردود', detail.referenceLabel, emphasize: true, section: 'بيانات المردود'),
                  SalesInfoItem('الرقم اليدوي', detail.manualReturnNo?.toString() ?? '—'),
                  SalesInfoItem('التاريخ', detail.date ?? '—'),
                  SalesInfoItem('نوع المردود', typeLabel ?? '—'),
                  SalesInfoItem('الفاتورة الأصلية', detail.originLabel),
                  SalesInfoItem('العملة', detail.currencyLabel),
                  SalesInfoItem('عدد السطور', '${detail.itemsCount}'),
                  SalesInfoItem('اسم العميل', detail.custName.isEmpty ? 'عميل نقدي' : detail.custName, emphasize: true, section: 'بيانات العميل'),
                  SalesInfoItem('الحساب المالي', detail.custNo?.toString() ?? '—'),
                  SalesInfoItem('الفرع', detail.branchNo?.toString() ?? '—'),
                  SalesInfoItem('المخزن', detail.storeNo?.toString() ?? '—'),
                  if (detail.note != null && detail.note!.trim().isNotEmpty)
                    SalesInfoItem('ملاحظات المردود', detail.note!, span: true, section: 'البيان'),
                ],
              ),
            ),
            const SizedBox(height: 6),
            SalesSectionCard(
              title: 'الأصناف المرتجعة (${detail.lines.length})',
              icon: Icons.list_alt_rounded,
              child: SalesDataTable(
                columns: const ['رقم الصنف', 'الصنف', 'الكمية', 'السعر', 'الإجمالي'],
                rows: rows,
                rightAlign: const [false, true, false, false, false],
                // كل الأعمدة على الشاشة دائماً: الاسم أعرض والأرقام متقاربة.
                // All columns on screen always: names wider, numbers close in size.
                flexes: const [0.9, 3.8, 1.2, 1.4, 1.6],
              ),
            ),
            const SizedBox(height: 6),
            SalesSectionCard(
              title: 'الخلاصة',
              icon: Icons.payments_outlined,
              child: SalesTotalsGrid(
                items: [
                  SalesInfoItem('الإجمالي', salesNumber(detail.total)),
                  SalesInfoItem('الخصم', salesNumber(detail.discount)),
                  SalesInfoItem('صافي المردود', salesNumber(detail.net), emphasize: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// ترويسة المردود: التدرّج الأحمر مع شارات النوع والتاريخ والفاتورة الأصلية بشكل مضغوط.
  /// The return header: the red gradient with type, date and origin-bill tags.
  Widget _letterheadHeader(SalesReturnDetail detail) {
    final typeLabel = detail.billTypeLabel;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.error, AppColors.primary],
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
                'مردود مبيعات ${detail.referenceLabel}',
                style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600),
              ),
            ],
          ),
          if (typeLabel != null || detail.date != null || detail.billNo != null) ...[
            const SizedBox(height: 5),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                if (typeLabel != null)
                  _headerTag(typeLabel, Icons.assignment_return_outlined),
                if (detail.date != null)
                  _headerTag('التاريخ: ${detail.date}', Icons.event_outlined),
                if (detail.billNo != null)
                  _headerTag('فاتورة أصلية: ${detail.originLabel}', Icons.receipt_outlined),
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

  Future<Uint8List> _buildPdf(SalesReturnDetail detail) => buildSalesReturnPdf(
        letterhead: _letterhead(),
        detail: detail,
        printedBy: _printedBy(),
      );

  Future<void> _print(SalesReturnDetail detail) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _buildPdf(detail);
      await Printing.layoutPdf(onLayout: (_) async => bytes);
      ref.read(salesRepositoryProvider).recordReturnActivity(
          widget.returnKey.returnNo, widget.returnKey.year,
          action: 'print');
    } catch (_) {
      _showMessage('تعذّرت الطباعة — تحقّق من إعدادات الطابعة');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export(SalesReturnDetail detail) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _buildPdf(detail);
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'sales-return-${detail.returnNo}-${detail.year}.pdf',
      );
      ref.read(salesRepositoryProvider).recordReturnActivity(
          widget.returnKey.returnNo, widget.returnKey.year,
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
