import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../data/models/voucher_model.dart';
import 'finance_card_parts.dart';

class VoucherCard extends StatelessWidget {
  final VoucherSummary voucher;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final bool busy;
  const VoucherCard({
    super.key,
    required this.voucher,
    required this.onTap,
    this.onEdit,
    this.onDelete,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) => FinanceCardFrame(
    onTap: onTap,
    children: [
      Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Icon(
            voucher.key.source == VoucherSource.bank
                ? Icons.account_balance_outlined
                : Icons.payments_outlined,
            size: 20,
            color: AppColors.primary,
          ),
          Text(
            '${voucher.key.no}/${voucher.key.year}',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          Text(financeDisplayDate(voucher.date)),
          FinanceBadge(voucher.title),
          if (voucher.isMulti) const FinanceBadge('متعدد'),
        ],
      ),
      const SizedBox(height: 8),
      Text('${voucher.accNo ?? '—'} — ${voucher.accName}', softWrap: true),
      const SizedBox(height: 4),
      Text(
        voucher.details.isEmpty ? 'بلا بيان' : voucher.details,
        softWrap: true,
      ),
      const SizedBox(height: 8),
      FinanceAmount(amount: voucher.amount, currency: voucher.curName),
      Text('القيد: ${voucher.entryNo}'),
      if (voucher.bankName?.isNotEmpty ?? false)
        Text('البنك: ${voucher.bankName}', softWrap: true),
      if (voucher.cheqNo?.isNotEmpty ?? false)
        Text('رقم الشيك: ${voucher.cheqNo}', softWrap: true),
      if (voucher.createdByName?.isNotEmpty ?? false)
        Text('المستخدم: ${voucher.createdByName}', softWrap: true),
      if (!voucher.isEditable) ...[
        const SizedBox(height: 6),
        FinanceBadge(
          voucher.isLinked ? 'مرتبط بفاتورة — للعرض فقط' : 'للعرض فقط',
          color: AppColors.textMuted,
        ),
      ],
      if (voucher.isEditable)
        Wrap(
          alignment: WrapAlignment.end,
          children: [
            if (onEdit != null)
              PermissionGate(
                code: '${voucher.key.direction.module}.update',
                child: IconButton(
                  tooltip: 'تعديل السند',
                  onPressed: busy ? null : onEdit,
                  icon: const Icon(Icons.edit_outlined),
                ),
              ),
            if (onDelete != null)
              PermissionGate(
                code: '${voucher.key.direction.module}.delete',
                child: IconButton(
                  tooltip: 'حذف السند',
                  color: AppColors.error,
                  onPressed:
                      busy
                          ? null
                          : () async {
                            if (await confirmFinanceAction(
                                  context,
                                  title: 'تأكيد حذف السند',
                                  message:
                                      'سيُحذف ${voucher.title} ${voucher.key.no}/${voucher.key.year} وقيده المحاسبي نهائياً. لا يمكن التراجع عن الحذف.',
                                  action: 'حذف',
                                  destructive: true,
                                ) &&
                                context.mounted) {
                              onDelete?.call();
                            }
                          },
                  icon: const Icon(Icons.delete_outline),
                ),
              ),
          ],
        ),
    ],
  );
}
