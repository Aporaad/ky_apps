import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/sales_invoice_summary_model.dart';
import 'sales_section_card.dart';

/// بطاقة فاتورة مبيعات في القائمة — مضغوطة بصفوف قليلة تختصر المعلومات.
/// A sales-invoice list card — compact rows that compress the information.
///
/// ── الشارة تُظهر نوع الفاتورة (نقدية/آجلة) لا حالة السداد، والقيم المالية تُختصر
///    في «الإجمالي» فقط مع عدد الأصناف — كما يقرأ المُدخل القائمة فعلياً.
/// ── The badge shows the bill type (cash/credit) rather than the payment state, and the
///    money reads as a single «الإجمالي» plus the items count — how a clerk scans the list.
///
/// النقر يفتح الاستعراض؛ وإجراءات الكتابة (تعديل/مردود/حذف) تُمرَّر عبر [actions] خلف
/// صلاحيتها. / Tapping opens the view; write actions come via [actions] behind their grants.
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
    final typeLabel = invoice.billTypeLabel;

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
              // السطر الأول: رقم الفاتورة + نوعها + التاريخ في سطر واحد مضغوط.
              // Line one: the bill number, its type and the date in one compact row.
              Row(
                children: [
                  Icon(
                    Icons.receipt_long_rounded,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    invoice.referenceLabel,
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
                      color: salesBillTypeColor(invoice.billType),
                      icon: invoice.billType == 2
                          ? Icons.hourglass_bottom_rounded
                          : Icons.payments_rounded,
                    ),
                  ],
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      invoice.date ?? '—',
                      textAlign: TextAlign.left,
                      maxLines: 1,
                      style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              // اسم العميل يظهر كاملاً بتقلّص متدرّج — لا قص ولا سطر ثانٍ يرفع البطاقة.
              // The customer name scales down in full — never clipped, never a second line.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  invoice.custName.isEmpty ? 'عميل غير مسمّى' : invoice.custName,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 5),
              // السطر المالي: الإجمالي وحده مع عدد الأصناف — بلا صافٍ ولا متبقي.
              // The money line: only the gross plus the items count — no net, no remaining.
              Row(
                children: [
                  _metric('الإجمالي', invoice.totalLabel, AppColors.primary),
                  const SizedBox(width: 14),
                  _metric('الأصناف', '${invoice.itemsCount ?? 0} صنف', AppColors.textSecondary),
                  const Spacer(),
                ],
              ),
              if (invoice.paymentMethod != null) ...[
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.payments_outlined, size: 12, color: AppColors.textMuted),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        invoice.paymentMethod!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                      ),
                    ),
                  ],
                ),
              ],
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

  /// قيمة مضغوطة: تسمية صغيرة فوق قيمة عريضة في مساحة أفقية واحدة.
  /// A compact metric: a small caption beside a bold value in one horizontal slot.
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
