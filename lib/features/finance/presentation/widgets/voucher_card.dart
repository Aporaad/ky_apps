import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../data/models/voucher_model.dart';
import 'finance_card_parts.dart';

/// بطاقة السند في القائمة — ثلاثة أسطر كبطاقة القيد: الهوية والمبلغ، الحساب، ثم البيان والإجراءات
/// The voucher card: the same three lines as the entry card — identity and amount, the account,
/// then the description sharing its row with the actions.
class VoucherCard extends StatelessWidget {
  final VoucherSummary voucher;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final bool busy;
  final String? updateCode;
  final String? deleteCode;
  const VoucherCard({
    super.key,
    required this.voucher,
    required this.onTap,
    this.onEdit,
    this.onDelete,
    this.busy = false,
    this.updateCode,
    this.deleteCode,
  });

  @override
  Widget build(BuildContext context) {
    // الحقائق المختصرة: القيد ثم البنك أو الشيك ثم المستخدم — في سطر واحد عند الضيق
    // The short facts: ledger entry, then bank/cheque, then the user — one ellipsised row.
    final facts = <String>[
      if (voucher.entryNo > 0) 'القيد: ${voucher.entryNo}',
      if (voucher.bankName?.isNotEmpty ?? false) 'البنك: ${voucher.bankName}',
      if (voucher.cheqNo?.isNotEmpty ?? false) 'الشيك: ${voucher.cheqNo}',
      if (voucher.createdByName?.isNotEmpty ?? false)
        'المستخدم: ${voucher.createdByName}',
    ];

    return FinanceCardFrame(
      onTap: onTap,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: _identity(context)),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: FinanceAmount(
                amount: voucher.amount,
                currency: voucher.curName,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${voucher.accNo ?? '—'} — ${voucher.accName}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
        Text(
          voucher.details.isEmpty ? 'بلا بيان' : voucher.details,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            Expanded(
              child: Text(
                facts.join('  •  '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
              ),
            ),
            if (voucher.isEditable && (onEdit != null || onDelete != null))
              Flexible(
                child: Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (onEdit != null)
                      PermissionGate(
                        code: updateCode ?? '${voucher.key.direction.module}.update',
                        child: FinanceActionIcon(
                          tooltip: 'تعديل السند',
                          onPressed: busy ? null : onEdit,
                          icon: Icons.edit_outlined,
                        ),
                      ),
                    if (onDelete != null)
                      PermissionGate(
                        code: deleteCode ?? '${voucher.key.direction.module}.delete',
                        child: FinanceActionIcon(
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
                          icon: Icons.delete_outline,
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _identity(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 2,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Icon(
        voucher.key.source == VoucherSource.bank
            ? Icons.account_balance_outlined
            : Icons.payments_outlined,
        size: 17,
        color: AppColors.primary,
      ),
      Text(
        '${voucher.key.no}/${voucher.key.year}',
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w800,
        ),
      ),
      Text(
        financeDisplayDate(voucher.date),
        style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
      ),
      FinanceBadge(voucher.title),
      if (voucher.isMulti) const FinanceBadge('متعدد'),
      // حالة القفل حالة في السند لا معلومة إضافية، فتُعرض حيث تُقرأ الحالات
      // A locked voucher says so where its other states are shown, not on a line of its own.
      if (!voucher.isEditable)
        FinanceBadge(
          voucher.isLinked ? 'مرتبط بفاتورة — للعرض فقط' : 'للعرض فقط',
          color: AppColors.textMuted,
        ),
    ],
  );
}
