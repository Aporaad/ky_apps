import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/purchase_parse.dart';
import '../../data/models/purchase_supplier_models.dart';
import '../providers/suppliers_providers.dart';
import '../screens/supplier_form_screen.dart';
import '../screens/supplier_view_screen.dart';

/// بطاقة مورد — الاسم والرصيد بعين المحاسب، وأربعة إجراءات: كشف/عرض/تعديل/حذف
/// A supplier card — the name and the balance as an accountant reads it, plus four actions:
/// statement, view, edit and delete.
///
/// ── الرصيد يُعرض بإشارته المعنوية: سالب الحساب = دائن للمورد، فيُطبع موجباً بعنوان «له».
///    المستخدم لا يقرأ دفتر أستاذ، بل يسأل: كم لفلان أو كم عليه؟
/// ── The balance is shown by meaning: a negative ledger means the supplier is owed, so it is
///    presented positive under «له». The user is not reading a ledger; they ask who owes whom.
class SupplierCard extends ConsumerWidget {
  const SupplierCard({super.key, required this.item});

  final SupplierModel item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authNotifierProvider);
    final settled = item.balanceType == 'zero';
    final owed = item.balance < 0;
    final balanceColor = settled
        ? AppColors.success
        : (owed ? AppColors.warning : AppColors.error);

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => SupplierViewScreen(provNo: item.provNo)),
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
                    color: balanceColor,
                    borderRadius: const BorderRadius.horizontal(left: Radius.circular(12)),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 10, 8, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.name,
                                softWrap: true,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.textPrimary,
                                  height: 1.35,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            _pill('عملة ${item.curNo}', AppColors.primary),
                            if (item.isShared) ...[
                              const SizedBox(width: 4),
                              _pill('حساب مشترك', AppColors.warning),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [
                            'رقم ${item.provNo}',
                            'حساب ${item.accNo ?? '—'}',
                            if (item.phone1 != null && item.phone1!.trim().isNotEmpty)
                              item.phone1!,
                          ].join('  ·  '),
                          softWrap: true,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: AppColors.textSecondary,
                            height: 1.4,
                          ),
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
                                  settled ? 'الرصيد' : (owed ? 'دائن (له)' : 'مدين (عليه)'),
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: balanceColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    settled ? '0' : purchaseNumber(item.displayBalance),
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                      color: balanceColor,
                                      height: 1.1,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 14),
                            Container(width: 0.7, height: 26, color: AppColors.border),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Wrap(
                                spacing: 5,
                                runSpacing: 4,
                                children: [
                                  _pill('${item.billCount} فاتورة', AppColors.primary),
                                  if (item.returnCount > 0)
                                    _pill('${item.returnCount} مردود', AppColors.warning),
                                  if (item.lastBuy != null)
                                    _pill(
                                      'آخر شراء ${purchaseFormatDate(item.lastBuy)}',
                                      AppColors.secondary,
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (auth.can(Perm.purchasesSuppliersStatement))
                              PermissionGate(
                                code: Perm.purchasesSuppliersStatement,
                                child: IconButton(
                                  tooltip: 'كشف الحساب',
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.receipt_long_outlined, size: 18),
                                  onPressed: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => SupplierStatementScreen(provNo: item.provNo),
                                    ),
                                  ),
                                ),
                              ),
                            if (auth.can(Perm.purchasesSuppliersUpdate))
                              PermissionGate(
                                code: Perm.purchasesSuppliersUpdate,
                                child: IconButton(
                                  tooltip: 'تعديل',
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.edit_outlined, size: 18),
                                  onPressed: () async {
                                    await Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => SupplierFormScreen(provNo: item.provNo),
                                      ),
                                    );
                                    await ref.read(suppliersListProvider.notifier).refreshNow();
                                  },
                                ),
                              ),
                            if (auth.can(Perm.purchasesSuppliersDelete))
                              PermissionGate(
                                code: Perm.purchasesSuppliersDelete,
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

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: color),
      ),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('حذف مورد'),
        content: const Text(
          'يُرفض الحذف إن كان للمورد فواتير أو مردودات أو حركات على حسابه. '
          'وإن كان حسابه خاصاً به وبلا حركة يُحذف معه.',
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
      await ref.read(suppliersRepositoryProvider).deleteSupplier(item.provNo);
      await ref.read(suppliersListProvider.notifier).refreshNow();
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }
}
