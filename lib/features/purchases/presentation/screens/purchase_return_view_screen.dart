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
import '../../data/models/purchase_invoice_models.dart';
import '../../data/models/purchase_parse.dart';
import '../../data/models/purchase_return_models.dart';
import '../providers/purchases_providers.dart';
import '../utils/purchase_return_pdf_builder.dart';
import '../widgets/purchase_document_sheet.dart';
import '../widgets/purchase_ui.dart';

/// استعراض مردود مشتريات — نفس ورقة الفاتورة مع مرجعها الأصلي
/// The purchase-return view — the invoice's very sheet plus its source reference.
class PurchaseReturnViewScreen extends ConsumerStatefulWidget {
  const PurchaseReturnViewScreen({
    super.key,
    required this.returnNo,
    required this.year,
  });

  final int returnNo;
  final int year;

  @override
  ConsumerState<PurchaseReturnViewScreen> createState() =>
      _PurchaseReturnViewScreenState();
}

class _PurchaseReturnViewScreenState
    extends ConsumerState<PurchaseReturnViewScreen> {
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
    final key = PurchaseBillKey(billNo: widget.returnNo, year: widget.year);
    final detail = ref.watch(purchaseReturnDetailProvider(key));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('مردود مشتريات ${widget.returnNo} / ${widget.year}'),
        actions: [
          PermissionGate(
            code: Perm.purchasesReturnsPrint,
            child: IconButton(
              tooltip: 'طباعة',
              icon: const Icon(Icons.print_rounded, size: 20),
              onPressed: detail.value == null || _busy
                  ? null
                  : () => _print(detail.value!),
            ),
          ),
          PermissionGate(
            code: Perm.purchasesReturnsPrint,
            child: IconButton(
              tooltip: 'تصدير PDF',
              icon: const Icon(Icons.picture_as_pdf_rounded, size: 20),
              onPressed: detail.value == null || _busy
                  ? null
                  : () => _export(detail.value!),
            ),
          ),
        ],
      ),
      body: detail.when(
        loading: () => PurchaseUi.loading(context),
        error: (error, _) => PurchaseUi.error(
          error.toString(),
          () => ref.invalidate(purchaseReturnDetailProvider(key)),
        ),
        data: (item) => _body(item),
      ),
    );
  }

  Widget _body(PurchaseReturnDetail item) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 600;

    return ReportZoomView(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(compact ? 6 : 12, 8, compact ? 6 : 12, 20),
        child: PurchaseDocumentSheet(
          letterhead: _letterhead(),
          title: 'مردود مشتريات رقم ${item.returnNo} / ${item.year}',
          compact: compact,
          metaChips: [
            'التاريخ: ${purchaseFormatDate(item.date)}',
            'النوع: ${item.typeLabel}',
            'من فاتورة: ${item.billNo ?? '—'} / ${item.billYear ?? '—'}',
            item.posted ? 'مرحّلة' : 'غير مرحّلة',
          ],
          children: [
            PurchaseInfoGrid(
              compact: compact,
              items: [
                // نفس توزيع مولّد PDF: المردود، المورد والمخزن، المحاسبة والعملة
                // The very grouping the PDF builder applies: return, supplier/store,
                // accounting & currency.
                PurchaseInfoItem('رقم المردود', '${item.returnNo} / ${item.year}', emphasize: true, section: 'بيانات المردود'),
                PurchaseInfoItem('الفاتورة الأصلية', '${item.billNo ?? '—'} / ${item.billYear ?? '—'}'),
                PurchaseInfoItem('تاريخ المردود', purchaseFormatDate(item.date)),
                PurchaseInfoItem('نوع المردود', item.typeLabel),
                PurchaseInfoItem('عدد السطور', item.lines.length.toString()),
                PurchaseInfoItem('المورد', item.provName ?? '—', emphasize: true, section: 'المورد والمخزن'),
                PurchaseInfoItem('رقم المخزن', item.storeNo?.toString() ?? '—'),
                PurchaseInfoItem('أدخلها', item.createdByName ?? '—'),
                PurchaseInfoItem('الحساب المدين', item.accNo?.toString() ?? '—', section: 'المحاسبة والعملة'),
                PurchaseInfoItem('الحساب الدائن', item.accNo1?.toString() ?? '—'),
                PurchaseInfoItem('رقم القيد', item.entryNo?.toString() ?? 'غير مرحّلة'),
                PurchaseInfoItem('الحالة', item.posted ? 'مرحّلة' : 'غير مرحّلة'),
                PurchaseInfoItem('العملة', item.curNo == 1 ? 'ريال يمني' : 'عملة ${item.curNo}'),
                PurchaseInfoItem('سعر الصرف', purchaseNumber(item.curPrice)),
                if (item.details != null && item.details!.trim().isNotEmpty)
                  PurchaseInfoItem('ملاحظات المردود', item.details!, span: true, section: 'البيان'),
              ],
            ),
            const SizedBox(height: 8),
            PurchaseFixedTable(
              compact: compact,
              columns: const [
                PurchaseSheetColumn('رقم الصنف', 8),
                PurchaseSheetColumn('الصنف', 28),
                PurchaseSheetColumn('الصنف الفرعي', 24),
                PurchaseSheetColumn('الكمية', 11, numeric: true),
                PurchaseSheetColumn('السعر', 12, numeric: true),
                PurchaseSheetColumn('الإجمالي', 14, numeric: true),
                PurchaseSheetColumn('سطر الفاتورة', 12, numeric: true),
              ],
              rows: [
                for (final line in item.lines)
                  [
                    '${line.sanfNo}',
                    line.sanfName ?? '—',
                    line.subName ?? '—',
                    purchaseNumber(line.qty),
                    purchaseNumber(line.price),
                    purchaseNumber(line.total),
                    line.seqSales?.toString() ?? '—',
                  ],
              ],
            ),
            const SizedBox(height: 8),
            PurchaseTotalsBar(
              compact: compact,
              items: [
                ('الإجمالي', purchaseNumber(item.total), false),
                ('الخصم', purchaseNumber(item.discount), false),
                ('الصافي', purchaseNumber(item.net), true),
                ('معادل الريال', purchaseNumber(item.netBase), true),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<Uint8List> _buildPdf(PurchaseReturnDetail item) =>
      buildPurchaseReturnPdf(
        letterhead: _letterhead(),
        detail: item,
        printedBy: _printedBy(),
      );

  Future<void> _print(PurchaseReturnDetail item) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _buildPdf(item);
      await Printing.layoutPdf(onLayout: (_) async => bytes);
      await ref
          .read(purchasesRepositoryProvider)
          .logReturnActivity(item.returnNo, item.year);
    } catch (_) {
      _message('تعذّرت الطباعة — تحقّق من إعدادات الطابعة');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export(PurchaseReturnDetail item) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _buildPdf(item);
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'purchase-return-${item.returnNo}-${item.year}.pdf',
      );
      await ref
          .read(purchasesRepositoryProvider)
          .logReturnActivity(item.returnNo, item.year);
    } catch (_) {
      _message('تعذّر تصدير الملف');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}
