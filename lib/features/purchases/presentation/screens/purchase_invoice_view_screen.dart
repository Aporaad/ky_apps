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
import '../providers/purchases_providers.dart';
import '../utils/purchase_invoice_pdf_builder.dart';
import '../widgets/purchase_document_sheet.dart';
import '../widgets/purchase_ui.dart';
import 'purchase_invoice_form_screen.dart';
import 'purchase_return_form_screen.dart';

/// استعراض فاتورة مشتريات — ورقة رسمية داخل `ReportZoomView` مع الطباعة والتصدير
/// The purchase-invoice view — a formal sheet inside ReportZoomView with print and export.
class PurchaseInvoiceViewScreen extends ConsumerStatefulWidget {
  const PurchaseInvoiceViewScreen({
    super.key,
    required this.billNo,
    required this.year,
  });

  final int billNo;
  final int year;

  @override
  ConsumerState<PurchaseInvoiceViewScreen> createState() =>
      _PurchaseInvoiceViewScreenState();
}

class _PurchaseInvoiceViewScreenState
    extends ConsumerState<PurchaseInvoiceViewScreen> {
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
    final key = PurchaseBillKey(billNo: widget.billNo, year: widget.year);
    final detail = ref.watch(purchaseInvoiceDetailProvider(key));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('فاتورة مشتريات ${widget.billNo} / ${widget.year}'),
        actions: [
          PermissionGate(
            code: Perm.purchasesPrint,
            child: IconButton(
              tooltip: 'طباعة',
              icon: const Icon(Icons.print_rounded, size: 20),
              onPressed: detail.value == null || _busy
                  ? null
                  : () => _print(detail.value!),
            ),
          ),
          PermissionGate(
            code: Perm.purchasesPrint,
            child: IconButton(
              tooltip: 'تصدير PDF',
              icon: const Icon(Icons.picture_as_pdf_rounded, size: 20),
              onPressed: detail.value == null || _busy
                  ? null
                  : () => _export(detail.value!),
            ),
          ),
          if (ref.watch(authNotifierProvider).can(Perm.purchasesReturnsCreate))
            IconButton(
              tooltip: 'إنشاء مردود',
              icon: const Icon(Icons.assignment_return_outlined, size: 20),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PurchaseReturnFormScreen(
                    billNo: widget.billNo,
                    billYear: widget.year,
                  ),
                ),
              ),
            ),
          if (ref.watch(authNotifierProvider).can(Perm.purchasesUpdate))
            IconButton(
              tooltip: 'تعديل',
              icon: const Icon(Icons.edit_outlined, size: 20),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PurchaseInvoiceFormScreen(
                    billNo: widget.billNo,
                    year: widget.year,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: detail.when(
        loading: () => PurchaseUi.loading(context),
        error: (error, _) => PurchaseUi.error(
          error.toString(),
          () => ref.invalidate(purchaseInvoiceDetailProvider(key)),
        ),
        data: (invoice) => _body(invoice),
      ),
    );
  }

  Widget _body(PurchaseInvoiceDetail invoice) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 600;

    return ReportZoomView(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(compact ? 6 : 12, 8, compact ? 6 : 12, 20),
        child: PurchaseDocumentSheet(
          letterhead: _letterhead(),
          title: 'فاتورة مشتريات رقم ${invoice.billNo} / ${invoice.year}',
          compact: compact,
          metaChips: [
            'التاريخ: ${purchaseFormatDate(invoice.date)}',
            'النوع: ${invoice.typeLabel}',
            invoice.posted ? 'مرحّلة' : 'غير مرحّلة',
          ],
          children: [
            PurchaseInfoGrid(
              compact: compact,
              items: [
                // نفس توزيع مولّد PDF: الفاتورة، المورد والمخزن، المحاسبة، القيد — بلا مربعات
                // The very grouping the PDF builder applies: invoice, supplier/store,
                // accounting, entry — with no separator boxes.
                PurchaseInfoItem('رقم الفاتورة', '${invoice.billNo} / ${invoice.year}', emphasize: true, section: 'بيانات الفاتورة'),
                PurchaseInfoItem('الرقم اليدوي', invoice.manualBillNo?.toString() ?? '—'),
                PurchaseInfoItem('فاتورة المورد', invoice.provBill ?? '—'),
                PurchaseInfoItem('تاريخ الفاتورة', purchaseFormatDate(invoice.date)),
                PurchaseInfoItem('المورد', invoice.provName ?? '—', emphasize: true, section: 'المورد والمخزن'),
                PurchaseInfoItem('المخزن', invoice.storeName ?? '—'),
                PurchaseInfoItem('رقم المخزن', invoice.storeNo?.toString() ?? '—'),
                PurchaseInfoItem('نوع الفاتورة', invoice.typeLabel),
                PurchaseInfoItem('الحساب المدين', invoice.accName ?? invoice.accNo?.toString() ?? '—', section: 'المحاسبة والعملة'),
                PurchaseInfoItem('الحساب الدائن', invoice.accName1 ?? invoice.accNo1?.toString() ?? '—'),
                PurchaseInfoItem(
                  'العملة',
                  invoice.curNo1 == 1
                      ? 'ريال يمني'
                      : 'عملة ${invoice.curNo1} · سعر ${purchaseNumber(invoice.curPrice1)}',
                ),
                PurchaseInfoItem('رقم القيد', invoice.entryNo?.toString() ?? 'غير مرحّلة', section: 'القيد المحاسبي'),
                PurchaseInfoItem('الحالة', invoice.posted ? 'مرحّلة' : 'غير مرحّلة'),
                PurchaseInfoItem('عدد السطور', invoice.lines.length.toString()),
                PurchaseInfoItem('أدخلها', invoice.createdByName ?? '—'),
                if (!invoice.storeIsStock)
                  const PurchaseInfoItem(
                    'أثر مخزني',
                    'مخزن مستثنى من أرصدة المخزون (مخزن قديم) — القيد المحاسبي قائم دون أثر مخزني.',
                    span: true,
                    section: 'تنبيه',
                  ),
                if (invoice.details != null && invoice.details!.trim().isNotEmpty)
                  PurchaseInfoItem('ملاحظات الفاتورة', invoice.details!, span: true, section: 'البيان'),
              ],
            ),
            const SizedBox(height: 8),
            PurchaseFixedTable(
              compact: compact,
              columns: const [
                PurchaseSheetColumn('رقم الصنف', 8),
                PurchaseSheetColumn('الصنف', 26),
                PurchaseSheetColumn('الصنف الفرعي', 22),
                PurchaseSheetColumn('الكمية', 10, numeric: true),
                PurchaseSheetColumn('السعر', 11, numeric: true),
                PurchaseSheetColumn('الخصم', 10, numeric: true),
                PurchaseSheetColumn('الإجمالي', 13, numeric: true),
                PurchaseSheetColumn('المعادل', 13, numeric: true),
              ],
              rows: [
                for (final line in invoice.lines)
                  [
                    '${line.sanfNo}',
                    line.sanfName ?? '—',
                    line.subName ?? '—',
                    purchaseNumber(line.qty),
                    purchaseNumber(line.price),
                    purchaseNumber(line.discount),
                    purchaseNumber(line.total),
                    purchaseNumber(line.stkTot),
                  ],
              ],
            ),
            const SizedBox(height: 8),
            PurchaseTotalsBar(
              compact: compact,
              items: [
                ('الإجمالي', purchaseNumber(invoice.total), false),
                ('الخصم', purchaseNumber(invoice.discount), false),
                ('الصافي', purchaseNumber(invoice.net), true),
                ('معادل الريال', purchaseNumber(invoice.netBase), true),
              ],
            ),
            if (invoice.returns.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.border, width: 0.8),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'المردودات المرتبطة',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 3),
                    for (final item in invoice.returns)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'مردود ${item.returnNo} · ${purchaseFormatDate(item.date)}',
                                softWrap: true,
                                style: const TextStyle(fontSize: 9.5),
                              ),
                            ),
                            Text(
                              purchaseNumber(item.net),
                              style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<Uint8List> _buildPdf(PurchaseInvoiceDetail invoice) =>
      buildPurchaseInvoicePdf(
        letterhead: _letterhead(),
        detail: invoice,
        printedBy: _printedBy(),
      );

  Future<void> _print(PurchaseInvoiceDetail invoice) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _buildPdf(invoice);
      await Printing.layoutPdf(onLayout: (_) async => bytes);
      await ref
          .read(purchasesRepositoryProvider)
          .logInvoiceActivity(invoice.billNo, invoice.year);
    } catch (_) {
      _message('تعذّرت الطباعة — تحقّق من إعدادات الطابعة');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export(PurchaseInvoiceDetail invoice) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _buildPdf(invoice);
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'purchase-invoice-${invoice.billNo}-${invoice.year}.pdf',
      );
      await ref
          .read(purchasesRepositoryProvider)
          .logInvoiceActivity(invoice.billNo, invoice.year);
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
