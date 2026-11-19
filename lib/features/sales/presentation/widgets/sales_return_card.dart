import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/sales_return_model.dart';
import 'sales_section_card.dart';

/// بطاقة مردود مبيعات في القائمة — بنفس ضغط بطاقة الفاتورة وصفوفها القليلة.
/// A sales-return list card — as compact as the invoice card, few tight rows.
///
/// ── الشارة تُظهر نوع المردود (نقدية/آجلة)، والقيم المالية تُختصر في «الإجمالي»
///    مع عدد الأصناف، وربط الفاتورة الأصلية يبقى ظاهراً لأنه مفتاح التتبع.
/// ── The badge shows the return type (cash/credit), the money reads as a single
///    «الإجمالي» plus the items count, and the origin bill stays visible — it is the
///    traceability key.
///
/// الإجراءات (تعديل/حذف) تُمرَّر عبر [actions] خلف صلاحيتها.
/// Actions (edit/delete) come via [actions] behind their grants.
class SalesReturnCard extends StatelessWidget {
  final SalesReturnSummary returnItem;
  final VoidCallback onTap;
  final List<Widget> actions;

  const SalesReturnCard({
    super.key,
    required this.returnItem,
    required this.onTap,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final typeLabel = returnItem.billTypeLabel;

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // السطر الأول: رقم المردود + نوعه + التاريخ.
              // Line one: the return number, its type and the date.
              Row(
                children: [
                  const Icon(
                    Icons.assignment_return_rounded,
                    size: 16,
                    color: AppColors.error,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    returnItem.referenceLabel,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (typeLabel != null) ...[
                    const SizedBox(width: 6),
                    SalesChip(
                      label: typeLabel,
                      color: salesBillTypeColor(returnItem.billType),
                      icon: returnItem.billType == 2
                          ? Icons.hourglass_bottom_rounded
                          : Icons.payments_rounded,
                    ),
                  ],
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      returnItem.date ?? '—',
                      textAlign: TextAlign.left,
                      maxLines: 1,
                      style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              // اسم العميل كاملاً بتقلّص متدرّج — سطر واحد بلا قص.
              // The customer name scales down in full — one line, never clipped.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  returnItem.custName.isEmpty ? 'عميل غير مسمّى' : returnItem.custName,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 5),
              // السطر المالي: الإجمالي + الأصناف + الفاتورة الأصلية في سطر واحد.
              // The money line: the gross, the items count and the origin bill in one row.
              Row(
                children: [
                  _metric('الإجمالي', returnItem.totalLabel, AppColors.error),
                  const SizedBox(width: 14),
                  _metric('الأصناف', '${returnItem.itemsCount ?? 0} صنف', AppColors.textSecondary),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      'من فاتورة ${returnItem.originLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.left,
                      style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
              if (actions.isNotEmpty) ...[
                const Divider(height: 12, thickness: 1),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: actions),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// قيمة مضغوطة: تسمية صغيرة بجانب قيمة عريضة.
  /// A compact metric: a small caption beside a bold value.
  Widget _metric(String label, String value, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(label, style: const TextStyle(fontSize: 10, color: AppColors.textMuted)),
        const SizedBox(width: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            maxLines: 1,
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: color),
          ),
        ),
      ],
    );
  }
}
