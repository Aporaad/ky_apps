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

  /// اسم العملة من مراجع النموذج — «ريال يمني» للرقم 1، ورقم احتياطي فقط عند غياب الاسم.
  /// Currency NAME from the form reference — «ريال يمني» for code 1, numeric only as a last resort.
  String _currencyNameFor(int curNo) {
    // اسم العملة من جدول CURRENCY أولاً؛ لا يُفترض «ريال يمني» إلا عند غياب الاسم فعلاً.
    // The CURRENCY table's name wins; «ريال يمني» is only a last resort when no name exists.
    final reference = ref.read(purchaseReferenceProvider).value;
    final name = reference?.currency(curNo)?.name.trim();
    if (name != null && name.isNotEmpty) return name;
    return curNo == 1 ? 'ريال يمني' : 'عملة $curNo';
  }

  /// اسم المخزن من مراجع النموذج برقمه — الشاشة تعرض الاسم لا الرقم.
  /// Store NAME resolved from the reference by its number — the sheet shows the name, never the number.
  String _storeNameFor(int? storeNo) {
    if (storeNo == null) return '—';
    final stores = ref.read(purchaseReferenceProvider).value?.stores;
    if (stores == null) return '—';
    for (final store in stores) {
      if (store.storeNo == storeNo) return store.name;
    }
    return '—';
  }

  @override
  Widget build(BuildContext context) {
    final key = PurchaseBillKey(billNo: widget.returnNo, year: widget.year);
    final detail = ref.watch(purchaseReturnDetailProvider(key));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          detail.value == null
              ? 'مردود مشتريات ${widget.returnNo} / ${widget.year}'
              : 'مردود مشتريات ${detail.value!.titleLabel}',
        ),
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
    final note = item.details?.trim();
    final hasNote = note != null && note.isNotEmpty;
    // عملة النظام (1) لا سعر صرف لها ولا معادل — الحقول تظهر للعملات الأجنبية فقط.
    // System currency (1) has no rate or equivalent — those fields are foreign-only.
    final foreign = item.curNo != 1;
    // الاشتراك بمراجع النموذج لتُستبدل تسميتا العملة والمخزن برقميهما عند جهوزيته على الشاشة.
    // Subscribe to the form reference so currency and store NAMES (not numbers) update on screen
    // once it loads; the print path resolves them at tap time.
    ref.watch(purchaseReferenceProvider);

    return ReportZoomView(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(compact ? 6 : 12, 8, compact ? 6 : 12, 20),
        child: PurchaseDocumentSheet(
          letterhead: _letterhead(),
          title: 'مردود مشتريات رقم ${item.titleLabel}',
          compact: compact,
          metaChips: [
            'التاريخ: ${purchaseFormatDate(item.date)}',
            'النوع: ${item.typeLabel}',
            'من فاتورة: ${item.billNo ?? '—'} / ${item.billYear ?? '—'}',
          ],
          children: [
            PurchaseInfoGrid(
              compact: compact,
              items: [
                // «البيان» و«أدخلها» في سطر أخير مستقل داخل قسم التفاصيل — لا أول الحقول،
                // ثم المورد والمخزن، فالمحاسبة والعملة.
                // «البيان» and «أدخلها» are the LAST row of the details section, then the
                // supplier & store, then accounting & currency.
                if (hasNote)
                  PurchaseInfoItem('البيان', note, section: 'تفاصيل المردود', startsRow: true, flex: 3)
                else
                  PurchaseInfoItem(
                    'أدخلها',
                    item.createdByName ?? '—',
                    section: 'تفاصيل المردود',
                    startsRow: true,
                    flex: 3,
                  ),
                if (hasNote)
                  PurchaseInfoItem('أدخلها', item.createdByName ?? '—', flex: 1),
                PurchaseInfoItem('المورد', item.provName ?? '—', emphasize: true, section: 'المورد والمخزن'),
                PurchaseInfoItem('المخزن', _storeNameFor(item.storeNo)),
                PurchaseInfoItem('الحساب المدين', item.accNo?.toString() ?? '—', section: 'المحاسبة والعملة'),
                PurchaseInfoItem('الحساب الدائن', item.accNo1?.toString() ?? '—'),
                PurchaseInfoItem('رقم القيد', item.entryNo?.toString() ?? '—'),
                PurchaseInfoItem('العملة', _currencyNameFor(item.curNo)),
                if (foreign)
                  PurchaseInfoItem('سعر الصرف', purchaseNumber(item.curPrice)),
              ],
            ),
            const SizedBox(height: 8),
            PurchaseFixedTable(
              compact: compact,
              columns: const [
                PurchaseSheetColumn('رقم الصنف', 8),
                PurchaseSheetColumn('الصنف', 32, wrap: true),
                PurchaseSheetColumn('الكمية', 12, numeric: true),
                PurchaseSheetColumn('السعر', 14, numeric: true),
                PurchaseSheetColumn('الإجمالي', 16, numeric: true),
              ],
              rows: [
                for (final line in item.lines)
                  [
                    '${line.sanfNo}',
                    line.displayName,
                    purchaseNumber(line.qty),
                    purchaseNumber(line.price),
                    purchaseNumber(line.total),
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
                if (foreign) ('معادل الريال', purchaseNumber(item.netBase), true),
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
        currencyName: _currencyNameFor(item.curNo),
        storeName: _storeNameFor(item.storeNo),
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
