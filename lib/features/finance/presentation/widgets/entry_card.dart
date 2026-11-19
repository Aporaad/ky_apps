import 'package:flutter/material.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../data/models/journal_entry_model.dart';
import 'finance_card_parts.dart';

/// بطاقة القيد في القائمة — ثلاثة أسطر: الهوية والمبلغ، البيان، ثم سطر التفاصيل والإجراءات
/// The entry card in a list: three lines — identity and amount, the description, then the short
/// facts sharing one row with the actions.
///
/// ── البطاقة لا تعرض «المصدر» ولا شارة «قيد صادر من نظام آخر»: كلاهما في شاشة الاستعراض،
///    وما تحتاجه القائمة هو التمييز السريع لا التبرير.
/// ── The card shows neither the source nor a "came from another system" badge: that belongs to
///    the view screen. A list needs a fast scan, not an explanation.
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
    // «عدد السطور» حقل محذوف من القسم كله: البطاقة تعرض ما يُقرأ لا ما يُعَدّ
    final facts = <String>[
      if (entry.createdByName?.isNotEmpty ?? false)
        'المستخدم: ${entry.createdByName}',
    ];

    return FinanceCardFrame(
      onTap: onTap,
      children: [
        // 1) الهوية يميناً والمبلغ يساراً في السطر نفسه / identity and money share one row
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: _identity(context)),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: FinanceAmount(amount: entry.total, currency: 'محلي'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        // 2) البيان يلتف إلى سطرين كحد أقصى / the description, at most two lines
        Text(
          entry.details.isEmpty ? 'بلا بيان' : entry.details,
          softWrap: true,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12.5, height: 1.35),
        ),
        const SizedBox(height: 2),
        // 3) الحقائق المختصرة مع أزرار الإجراء في سطر واحد / facts and actions in one row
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
            if (voucher != null && onOpenVoucher != null)
              Flexible(
                child: PermissionGate(
                  code: voucher.key.direction.viewCode,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      onPressed: busy ? null : onOpenVoucher,
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: const Size(0, 30),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        'فتح ${voucher.key.direction.label} ${voucher.key.no}/${voucher.key.year}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                ),
              ),
            if (entry.isEditable) ...[
              if (onEdit != null)
                PermissionGate(
                  code: '$module.update',
                  child: PermissionGate(
                    code: entry.isClosing ? Perm.journalClosingCreate : null,
                    child: FinanceActionIcon(
                      tooltip: 'تعديل القيد',
                      onPressed: busy ? null : onEdit,
                      icon: Icons.edit_outlined,
                    ),
                  ),
                ),
              if (!entry.isPosted && onPost != null)
                PermissionGate(
                  code: Perm.journalTempPost,
                  child: FinanceActionIcon(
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
                    icon: Icons.publish_outlined,
                  ),
                ),
              if (onDelete != null)
                PermissionGate(
                  code: '$module.delete',
                  child: PermissionGate(
                    code: entry.isClosing ? Perm.journalClosingCreate : null,
                    child: FinanceActionIcon(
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
                      icon: Icons.delete_outline,
                    ),
                  ),
                ),
            ],
          ],
        ),
      ],
    );
  }

  /// الرقم والتاريخ والشارة — تتلف للأسفل عند النص الكبير بدل أن تتقطع
  /// Number, date and the kind badge — wrapping downward on large text instead of clipping.
  Widget _identity(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 2,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Icon(
        entry.isClosing ? Icons.lock_clock : Icons.menu_book_outlined,
        color: AppColors.primary,
        size: 17,
      ),
      Text(
        '#${entry.entryNo}',
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w800,
        ),
      ),
      Text(
        financeDisplayDate(entry.date),
        style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
      ),
      FinanceBadge(entry.typeName.isEmpty ? entry.title : entry.typeName),
      if (entry.periodic) const FinanceBadge('دوري'),
    ],
  );
}
