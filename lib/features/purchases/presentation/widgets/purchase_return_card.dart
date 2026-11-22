import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/purchase_parse.dart';
import '../../data/models/purchase_return_models.dart';
import '../providers/purchases_providers.dart';
import '../screens/purchase_return_view_screen.dart';

/// بطاقة مردود مشتريات — شريط لوني، رقم المردود، ومرجعه من الفاتورة الأصلية
/// A purchase-return card — a coloured spine, the return number and its source invoice.
///
/// ── رقم الفاتورة الأصلية يظهر دائماً في البطاقة: مردود بلا مرجعه لا يُدقَّق، وتصفيته من
///    القائمة لا تعني إسقاط مرجعه منها.
/// ── The source invoice always shows on the card: a return without its reference cannot be
///    audited, and filtering the list must never drop that reference.
class PurchaseReturnCard extends ConsumerWidget {
  const PurchaseReturnCard({super.key, required this.item});

  final PurchaseReturnSummary item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authNotifierProvider);
    final accent = AppColors.warning;

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PurchaseReturnViewScreen(
              returnNo: item.returnNo,
              year: item.year,
            ),
          ),
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border.withValues(alpha: 0.75)),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 4,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.horizontal(left: Radius.circular(12)),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 10, 8, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'مردود ${item.manualReturnNo ?? item.returnNo}',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '· ${item.year}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const Spacer(),
                            _pill(item.typeLabel, accent),
                            const SizedBox(width: 4),
                            // عدد الأصناف بدل حالة الترحيل: رقم صغير مباشر على البطاقة.
                            // The line count replaces the posting state.
                            _pill(
                              '${item.itemsCount} صنف',
                              AppColors.textSecondary,
                              icon: Icons.inventory_2_outlined,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.provName ?? '—',
                          softWrap: true,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            const Icon(
                              Icons.receipt_long_outlined,
                              size: 12,
                              color: AppColors.textMuted,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                [
                                  'من فاتورة ${item.billNo ?? '—'} / ${item.billYear ?? '—'}',
                                  purchaseFormatDate(item.date),
                                  item.curName?.trim().isNotEmpty == true
                                      ? item.curName!.trim()
                                      : item.curNo == 1
                                          ? 'ريال يمني'
                                          : 'عملة ${item.curNo}',
                                ].join('  ·  '),
                                softWrap: true,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: AppColors.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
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
                                    purchaseNumber(item.net),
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
                            if (item.curNo != 1) ...[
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
                                      purchaseNumber(item.netBase),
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
                            if (auth.can(Perm.purchasesReturnsDelete))
                              PermissionGate(
                                code: Perm.purchasesReturnsDelete,
                                child: IconButton(
                                  tooltip: 'حذف',
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: AppColors.error,
                                  ),
                                  onPressed: () => _delete(context, ref),
                                ),
                              ),
                          ],
                        ),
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

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('حذف مردود'),
        content: Text(
          'سيُحذف المردود وقيده المحاسبي وتعود الكمية إلى المخزون.\nمردود ${item.returnNo}',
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
      await ref.read(purchasesRepositoryProvider).deleteReturn(item.returnNo, item.year);
      await ref.read(purchaseReturnsListProvider.notifier).refreshNow();
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }
}
