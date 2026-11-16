import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/sales_invoice_summary_model.dart';
import 'sales_section_card.dart';

/// بطاقة فاتورة مبيعات في القائمة. / one sales-invoice card in the list.
///
/// النقر يفتح الاستعراض؛ وصف الإجراءات (تعديل/مردود/حذف) يُمرَّر عبر [actions] ويُفعَّل
/// في مرحلة الكتابة خلف `PermissionGate`. في مرحلة القراءة تبقى البطاقة بلا إجراءات كتابة.
/// Tapping opens the view; the action row (edit/return/delete) is supplied via [actions] and
/// enabled in the write phase behind PermissionGate. In read-only mode the card has no write row.
class SalesInvoiceCard extends StatelessWidget {
  final SalesInvoiceSummary invoice;
  final VoidCallback onTap;
  final List<Widget> actions;

  const SalesInvoiceCard({
    super.key,
    required this.invoice,
    required this.onTap,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final status = invoice.paymentStatus;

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
                  const Icon(
                    Icons.receipt_long_rounded,
                    size: 18,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    invoice.referenceLabel,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      invoice.date ?? '—',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                  if (status != null)
                    SalesChip(
                      label: status.label,
                      color: salesStatusColor(status),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              // اسم العميل يأخذ عرضه كاملاً مهما طال — بلا إخفاء ولا قص
              // The customer name takes the full width however long it is — never hidden or cut.
              Text(
                invoice.custName.isEmpty ? 'عميل غير مسمّى' : invoice.custName,
                maxLines: 2,
                softWrap: true,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 14,
                runSpacing: 4,
                children: [
                  _metric('الصافي', invoice.netLabel, AppColors.primary),
                  _metric('المتبقي', invoice.remainingLabel, salesStatusColor(status)),
                  _metric('الأصناف', '${invoice.itemsCount ?? 0}', AppColors.textSecondary),
                ],
              ),
              if (invoice.paymentMethod != null) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.payments_outlined,
                        size: 13, color: AppColors.textMuted),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        invoice.paymentMethod!,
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
              ],
              if (actions.isNotEmpty) ...[
                const Divider(height: 18, thickness: 1),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: actions,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _metric(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color),
          ),
        ),
      ],
    );
  }
}
