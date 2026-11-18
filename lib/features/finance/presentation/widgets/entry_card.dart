import 'package:flutter/material.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../data/models/journal_entry_model.dart';
import 'finance_card_parts.dart';

class EntryCard extends StatelessWidget {
  final JournalEntrySummary entry;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onOpenVoucher;
  final VoidCallback? onPost;
  final VoidCallback? onDelete;
  final bool busy;
  const EntryCard({
    super.key,
    required this.entry,
    required this.onTap,
    this.onEdit,
    this.onOpenVoucher,
    this.onPost,
    this.onDelete,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    final module = entry.status.module;
    final voucher = entry.voucher;
    return FinanceCardFrame(
      onTap: onTap,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Icon(Icons.menu_book_outlined, color: AppColors.primary, size: 20),
            Text(
              '#${entry.entryNo}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Text(financeDisplayDate(entry.date)),
            FinanceBadge(entry.typeName.isEmpty ? entry.title : entry.typeName),
            if (entry.periodic) const FinanceBadge('دوري'),
          ],
        ),
        if (entry.sourceName.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('المصدر: ${entry.sourceName}', softWrap: true),
        ],
        const SizedBox(height: 8),
        Text(
          entry.details.isEmpty ? 'بلا بيان' : entry.details,
          softWrap: true,
        ),
        const SizedBox(height: 8),
        FinanceAmount(amount: entry.total, currency: 'محلي'),
        Text('عدد السطور: ${entry.linesCount}'),
        if (entry.createdByName?.isNotEmpty ?? false)
          Text('المستخدم: ${entry.createdByName}', softWrap: true),
        if (!entry.isEditable && voucher == null) ...[
          const SizedBox(height: 6),
          FinanceBadge(
            'قيد صادر من نظام آخر — للعرض فقط',
            color: AppColors.textMuted,
          ),
        ],
        Wrap(
          spacing: 4,
          alignment: WrapAlignment.end,
          children: [
            if (voucher != null && onOpenVoucher != null)
              PermissionGate(
                code: voucher.key.direction.viewCode,
                child: TextButton.icon(
                  onPressed: busy ? null : onOpenVoucher,
                  icon: const Icon(Icons.open_in_new),
                  label: Text(
                    'فتح ${voucher.key.direction.label} ${voucher.key.no}/${voucher.key.year}',
                  ),
                ),
              ),
            if (entry.isEditable) ...[
              if (onEdit != null)
                PermissionGate(
                  code: '$module.update',
                  child: PermissionGate(
                    code: entry.isClosing ? Perm.journalClosingCreate : null,
                    child: IconButton(
                      tooltip: 'تعديل القيد',
                      onPressed: busy ? null : onEdit,
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  ),
                ),
              if (!entry.isPosted && onPost != null)
                PermissionGate(
                  code: Perm.journalTempPost,
                  child: IconButton(
                    tooltip: 'ترحيل القيد',
                    color: AppColors.success,
                    onPressed:
                        busy
                            ? null
                            : () async {
                              if (await confirmFinanceAction(
                                    context,
                                    title: 'ترحيل القيد',
                                    message:
                                        'ترحيل القيد ${entry.entryNo} إلى القيود المرحلة بنفس الرقم؟',
                                    action: 'ترحيل',
                                  ) &&
                                  context.mounted) {
                                onPost?.call();
                              }
                            },
                    icon: const Icon(Icons.publish_outlined),
                  ),
                ),
              if (onDelete != null)
                PermissionGate(
                  code: '$module.delete',
                  child: PermissionGate(
                    code: entry.isClosing ? Perm.journalClosingCreate : null,
                    child: IconButton(
                      tooltip: 'حذف القيد',
                      color: AppColors.error,
                      onPressed:
                          busy
                              ? null
                              : () async {
                                if (await confirmFinanceAction(
                                      context,
                                      title: 'تأكيد حذف القيد',
                                      message:
                                          'سيُحذف القيد ${entry.entryNo} وسطورُه نهائياً. لا يمكن التراجع عن الحذف.',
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
                ),
            ],
          ],
        ),
      ],
    );
  }
}
