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

  /// اسم العملة من مراجع النموذج — «ريال يمني» للرقم 1، ولاحقاً رقم احتياطي عند غياب الاسم.
  /// Currency NAME from the form reference: «ريال يمني» for code 1, a numeric label only as a
  /// last resort when the reference has not loaded. Same label feeds screen and print.
  String _currencyNameFor(int curNo) {
    // اسم العملة من جدول CURRENCY أولاً؛ لا يُفترض «ريال يمني» إلا عند غياب الاسم فعلاً.
    // The CURRENCY table's name wins; «ريال يمني» is only a last resort when no name exists.
    final reference = ref.read(purchaseReferenceProvider).value;
    final name = reference?.currency(curNo)?.name.trim();
    if (name != null && name.isNotEmpty) return name;
    return curNo == 1 ? 'ريال يمني' : 'عملة $curNo';
  }

  @override
  Widget build(BuildContext context) {
    final key = PurchaseBillKey(billNo: widget.billNo, year: widget.year);
    final detail = ref.watch(purchaseInvoiceDetailProvider(key));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          detail.value == null
              ? 'فاتورة مشتريات ${widget.billNo} / ${widget.year}'
              : 'فاتورة مشتريات ${detail.value!.titleLabel}',
        ),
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
    final note = invoice.details?.trim();
    final hasNote = note != null && note.isNotEmpty;
    // عملة النظام (1) لا سعر صرف لها ولا معادل — الحقول تظهر للعملات الأجنبية فقط.
    // System currency (1) has no rate or equivalent — those fields are foreign-only.
    final foreign = invoice.curNo1 != 1;
    // الاشتراك بمراجع النموذج كي تُستبدل تسمية العملة برقمها عند جهوزيتها على الشاشة.
    // Subscribe to the form reference so the currency NAME (not its number) updates on screen
    // once it loads; the print path resolves it at tap time.
    ref.watch(purchaseReferenceProvider);

    return ReportZoomView(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(compact ? 6 : 12, 8, compact ? 6 : 12, 20),
        child: PurchaseDocumentSheet(
          letterhead: _letterhead(),
          title: 'فاتورة مشتريات رقم ${invoice.titleLabel}',
          compact: compact,
          metaChips: [
            'التاريخ: ${purchaseFormatDate(invoice.date)}',
            'النوع: ${invoice.typeLabel}',
          ],
          children: [
            PurchaseInfoGrid(
              compact: compact,
              items: [
                // «البيان» و«أدخلها» في سطر أخير مستقل داخل قسم التفاصيل — لا أول الحقول.
                // ثم المورد والمخزن، فالمحاسبة والعملة. بلا تكرار لما في الأعلى،
                // وبلا فرع/رقم مخزن/عدد سطور/حالة.
                // «البيان» and «أدخلها» are the LAST row of the details section, never its
                // first; then supplier & store, then accounting & currency.
                PurchaseInfoItem('الرقم اليدوي', invoice.manualBillNo?.toString() ?? '—', section: 'تفاصيل الفاتورة'),
                PurchaseInfoItem('فاتورة المورد', invoice.provBill ?? '—'),
                if (!invoice.storeIsStock)
                  const PurchaseInfoItem(
                    'تنبيه',
                    'مخزن مستثنى من أرصدة المخزون (مخزن قديم) — القيد المحاسبي قائم دون أثر مخزني.',
                    span: true,
                  ),
                if (hasNote) PurchaseInfoItem('البيان', note, startsRow: true, flex: 3),
                PurchaseInfoItem(
                  'أدخلها',
                  invoice.createdByName ?? '—',
                  startsRow: !hasNote,
                  flex: hasNote ? 1 : 3,
                ),
                PurchaseInfoItem('المورد', invoice.provName ?? '—', emphasize: true, section: 'المورد والمخزن'),
                PurchaseInfoItem('المخزن', invoice.storeName ?? '—'),
                PurchaseInfoItem('الحساب المدين', invoice.accName ?? invoice.accNo?.toString() ?? '—', section: 'المحاسبة والعملة'),
                PurchaseInfoItem('الحساب الدائن', invoice.accName1 ?? invoice.accNo1?.toString() ?? '—'),
                PurchaseInfoItem('رقم القيد', invoice.entryNo?.toString() ?? '—'),
                PurchaseInfoItem('العملة', _currencyNameFor(invoice.curNo1)),
                if (foreign)
                  PurchaseInfoItem('سعر الصرف', purchaseNumber(invoice.curPrice1)),
              ],
            ),
            const SizedBox(height: 8),
            PurchaseFixedTable(
              compact: compact,
              columns: [
                const PurchaseSheetColumn('رقم الصنف', 8),
                const PurchaseSheetColumn('الصنف', 30, wrap: true),
                const PurchaseSheetColumn('الكمية', 11, numeric: true),
                const PurchaseSheetColumn('السعر', 14, numeric: true),
                const PurchaseSheetColumn('الخصم', 11, numeric: true),
                const PurchaseSheetColumn('الإجمالي', 15, numeric: true),
                if (foreign) const PurchaseSheetColumn('المعادل', 15, numeric: true),
              ],
              rows: [
                for (final line in invoice.lines)
                  [
                    '${line.sanfNo}',
                    line.displayName,
                    purchaseNumber(line.qty),
                    purchaseNumber(line.price),
                    purchaseNumber(line.discount),
                    purchaseNumber(line.total),
                    if (foreign) purchaseNumber(line.stkTot),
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
                if (foreign) ('معادل الريال', purchaseNumber(invoice.netBase), true),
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
        currencyName: _currencyNameFor(invoice.curNo1),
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
