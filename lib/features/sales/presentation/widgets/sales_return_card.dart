import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/sales_return_model.dart';

/// بطاقة مردود مبيعات في القائمة. / one sales-return card in the list.
///
/// الإجراءات (تعديل/حذف) تُمرَّر عبر [actions] وتُفعَّل خلف `PermissionGate` في مرحلة الكتابة.
/// Actions (edit/delete) come via [actions], enabled behind PermissionGate in the write phase.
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
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.assignment_return_rounded,
                      size: 18, color: AppColors.error),
                  const SizedBox(width: 6),
                  Text(
                    returnItem.referenceLabel,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      returnItem.date ?? '—',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                  Text(
                    'صافي ${returnItem.netLabel}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: AppColors.error,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                returnItem.custName.isEmpty ? 'عميل غير مسمّى' : returnItem.custName,
                maxLines: 2,
                softWrap: true,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.receipt_long_rounded,
                      size: 13, color: AppColors.textMuted),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      'الفاتورة الأصلية: ${returnItem.originLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              if (actions.isNotEmpty) ...[
                const Divider(height: 18, thickness: 1),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: actions),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
