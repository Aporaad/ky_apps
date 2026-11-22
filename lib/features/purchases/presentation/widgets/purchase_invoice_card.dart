import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/purchase_invoice_models.dart';
import '../../data/models/purchase_parse.dart';
import '../providers/purchases_providers.dart';
import '../screens/purchase_invoice_form_screen.dart';
import '../screens/purchase_invoice_view_screen.dart';
import '../screens/purchase_return_form_screen.dart';

/// بطاقة فاتورة مشتريات — شريط لوني للنوع، رقم بارز، مبلغ الصافي والمعادل، وإجراءات محمية
/// A purchase invoice card — a type-coloured spine, a prominent number, the net and its riyal
/// equivalent, and gated actions.
///
/// ── لماذا أُعيد تصميمها؟ البطاقة السابقة كانت صفوفاً متراصّة بلا هرمية: الرقم والمبلغ
///    والمورد بالحجم نفسه، فيحتاج المستخدم ثوانيَ ليجد ما يبحث عنه في قائمة من مئات الفواتير.
/// ── Why redesigned: the old card stacked rows without hierarchy — number, amount and supplier
///    at the same weight — so finding one bill among hundreds took seconds of scanning.
class PurchaseInvoiceCard extends ConsumerWidget {
  const PurchaseInvoiceCard({
    super.key,
    required this.invoice,
    required this.onChanged,
  });

  final PurchaseInvoiceSummary invoice;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authNotifierProvider);
    final accent = invoice.isCash ? AppColors.success : AppColors.primary;

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PurchaseInvoiceViewScreen(
                billNo: invoice.billNo,
                year: invoice.year,
              ),
            ),
          );
          await onChanged();
        },
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border.withValues(alpha: 0.75)),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // شريط النوع: إشارة بصرية تُغني عن قراءة الشارة
                // The type spine: a visual cue that saves reading the chip.
                Container(
                  width: 4,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(12),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 10, 8, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _head(accent),
                        const SizedBox(height: 6),
                        _supplierLine(),
                        const SizedBox(height: 3),
                        _metaLine(),
                        const SizedBox(height: 8),
                        _amounts(),
                        const SizedBox(height: 2),
                        _actions(context, ref, auth),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _head(Color accent) {
    return Row(
      children: [
        Text(
          'فاتورة ${invoice.manualBillNo ?? invoice.billNo}',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          '· ${invoice.year}',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: AppColors.textSecondary,
          ),
        ),
        const Spacer(),
        _pill(invoice.typeLabel, accent),
        const SizedBox(width: 4),
        // عدد الأصناف بدل حالة الترحيل: رقم صغير مباشر على البطاقة.
        // The line count replaces the posting state: one small, direct number.
        _pill(
          '${invoice.itemsCount} صنف',
          AppColors.textSecondary,
          icon: Icons.inventory_2_outlined,
        ),
      ],
    );
  }

  Widget _supplierLine() {
    return Text(
      invoice.provName ?? '—',
      softWrap: true,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w800,
        color: AppColors.textPrimary,
        height: 1.35,
      ),
    );
  }

  Widget _metaLine() {
    // المخزن ورقم فاتورة المورد حُذفا من البطاقة بطلب المستخدم؛
    // واسم العملة يأتي من جدول CURRENCY لا من رقمها.
    // The store and the supplier's bill number are removed from the card by request;
    // the currency name comes from the CURRENCY table, never from its number.
    final currency = invoice.curName?.trim();
    final parts = [
      purchaseFormatDate(invoice.date),
      if (currency != null && currency.isNotEmpty)
        currency
      else if (invoice.curNo1 == 1)
        'ريال يمني'
      else
        'عملة ${invoice.curNo1}',
    ];

    return Row(
      children: [
        const Icon(Icons.info_outline_rounded, size: 12, color: AppColors.textMuted),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            parts.join('  ·  '),
            softWrap: true,
            style: TextStyle(
              fontSize: 10.5,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }

  Widget _amounts() {
    // «معادل الريال» لا يظهر في عملة النظام (1) — للعملات الأجنبية فقط.
    // The riyal equivalent hides for system currency (1) — foreign currencies only.
    final foreign = invoice.curNo1 != 1;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'الصافي',
              style: TextStyle(fontSize: 9, color: AppColors.textSecondary),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                purchaseNumber(invoice.net),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textPrimary,
                  height: 1.1,
                ),
              ),
            ),
          ],
        ),
        if (foreign) ...[
          const SizedBox(width: 14),
          Container(width: 0.7, height: 26, color: AppColors.border),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'معادل الريال',
                style: TextStyle(fontSize: 9, color: AppColors.textSecondary),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  purchaseNumber(invoice.netBase),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.success,
                    height: 1.1,
                  ),
                ),
              ),
            ],
          ),
        ],
        const Spacer(),
        if (invoice.returnCount > 0)
          _pill(
            'مردودات ${invoice.returnCount}',
            AppColors.warning,
            icon: Icons.assignment_return_outlined,
          ),
      ],
    );
  }

  Widget _actions(BuildContext context, WidgetRef ref, AuthState auth) {
    final buttons = <Widget>[];

    if (auth.can(Perm.purchasesReturnsCreate)) {
      buttons.add(
        PermissionGate(
          code: Perm.purchasesReturnsCreate,
          child: IconButton(
            tooltip: 'إنشاء مردود',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.assignment_return_outlined, size: 18),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PurchaseReturnFormScreen(
                    billNo: invoice.billNo,
                    billYear: invoice.year,
                  ),
                ),
              );
              await onChanged();
            },
          ),
        ),
      );
    }

    if (auth.can(Perm.purchasesUpdate)) {
      buttons.add(
        PermissionGate(
          code: Perm.purchasesUpdate,
          child: IconButton(
            tooltip: 'تعديل',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.edit_outlined, size: 18),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PurchaseInvoiceFormScreen(
                    billNo: invoice.billNo,
                    year: invoice.year,
                  ),
                ),
              );
              await onChanged();
            },
          ),
        ),
      );
    }

    if (auth.can(Perm.purchasesDelete)) {
      buttons.add(
        PermissionGate(
          code: Perm.purchasesDelete,
          child: IconButton(
            tooltip: 'حذف',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.error),
            onPressed: () => _confirmDelete(context, ref),
          ),
        ),
      );
    }

    if (buttons.isEmpty) return const SizedBox.shrink();

    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: Row(mainAxisSize: MainAxisSize.min, children: buttons),
    );
  }

  Widget _pill(String text, Color color, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 3),
          ],
          Text(
            text,
            style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: color),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('حذف فاتورة مشتريات'),
        content: Text(
          'سيُحذف المستند وقيده المحاسبي نهائياً، ويُرفض الحذف إن كان له مردودات أو إن جعل رصيد صنف سالباً.\n'
          'فاتورة ${invoice.billNo} · ${invoice.year}',
          softWrap: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await ref
          .read(purchasesRepositoryProvider)
          .deleteInvoice(invoice.billNo, invoice.year);
      await onChanged();
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }
}
