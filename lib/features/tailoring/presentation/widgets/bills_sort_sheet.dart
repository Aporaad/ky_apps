import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/cutting_bill_filter_options_model.dart';

/// نتيجة لوحة الفرز: الحقل والاتجاه معاً
/// The sort sheet result: the field and the direction together.
typedef BillsSortResult = ({CuttingBillSortField field, bool desc});

/// لوحة فرز قائمة فواتير التفصيل — تصاعدياً وتنازلياً
/// The cutting-bill list sort sheet — ascending and descending.
///
/// الحقول هي القائمة البيضاء على الخادم حرفياً (التاريخ، رقم الفاتورة، الرقم اليدوي،
/// السنة، اسم العميل، الإجمالي، الصافي، عدد الموديلات، عدد القطع، مرحلة التنفيذ).
/// The fields are literally the server's whitelist (date, bill number, manual number,
/// year, customer name, total, net, models count, pieces count, workflow stage).
class BillsSortSheet extends StatefulWidget {
  final CuttingBillSortField current;
  final bool desc;
  final bool editMode;

  const BillsSortSheet({
    super.key,
    required this.current,
    required this.desc,
    this.editMode = false,
  });

  @override
  State<BillsSortSheet> createState() => _BillsSortSheetState();
}

class _BillsSortSheetState extends State<BillsSortSheet> {
  late CuttingBillSortField _field = widget.current;
  late bool _desc = widget.desc;

  /// أيقونة معبّرة لكل حقل فرز / an expressive icon per sort field
  IconData _iconOf(CuttingBillSortField field) => switch (field) {
    CuttingBillSortField.date => Icons.event_rounded,
    CuttingBillSortField.billNo => Icons.tag_rounded,
    CuttingBillSortField.manualNo => Icons.numbers_rounded,
    CuttingBillSortField.year => Icons.calendar_today_rounded,
    CuttingBillSortField.customer => Icons.person_rounded,
    CuttingBillSortField.total => Icons.payments_rounded,
    CuttingBillSortField.net => Icons.account_balance_wallet_rounded,
    CuttingBillSortField.models => Icons.checkroom_rounded,
    CuttingBillSortField.pieces => Icons.content_cut_rounded,
    CuttingBillSortField.stage => Icons.timeline_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final fields =
        widget.editMode
            ? const [
              CuttingBillSortField.date,
              CuttingBillSortField.billNo,
              CuttingBillSortField.manualNo,
              CuttingBillSortField.customer,
              CuttingBillSortField.total,
            ]
            : CuttingBillSortField.values;

    return Padding(
      padding: EdgeInsets.only(
        left: 18,
        right: 18,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 18,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.sort_rounded, size: 20, color: AppColors.primary),
                const SizedBox(width: 8),
                Text(
                  'ترتيب الفواتير',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(null),
                  icon: const Icon(Icons.close_rounded, size: 20),
                  tooltip: 'إغلاق',
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 10),
            // اتجاه الفرز قرار مستقل عن الحقل — شريط اختيار صريح
            // The direction is a decision independent of the field — an explicit chooser.
            Row(
              children: [
                Expanded(
                  child: _directionChip(
                    label: 'تصاعدي',
                    icon: Icons.arrow_upward_rounded,
                    selected: !_desc,
                    onTap: () => setState(() => _desc = false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _directionChip(
                    label: 'تنازلي',
                    icon: Icons.arrow_downward_rounded,
                    selected: _desc,
                    onTap: () => setState(() => _desc = true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: fields.length,
                separatorBuilder: (_, __) => const SizedBox(height: 6),
                itemBuilder: (_, index) {
                  final field = fields[index];
                  final selected = field == _field;
                  return Material(
                    color:
                        selected
                            ? AppColors.primary.withValues(alpha: 0.08)
                            : AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setState(() => _field = field),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color:
                                selected ? AppColors.primary : AppColors.border,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _iconOf(field),
                              size: 17,
                              color:
                                  selected
                                      ? AppColors.primary
                                      : AppColors.textSecondary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                field.label,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color:
                                      selected
                                          ? AppColors.primary
                                          : AppColors.textPrimary,
                                ),
                              ),
                            ),
                            if (selected)
                              Icon(
                                _desc
                                    ? Icons.arrow_downward_rounded
                                    : Icons.arrow_upward_rounded,
                                size: 16,
                                color: AppColors.primary,
                              ),
                            if (selected) const SizedBox(width: 6),
                            Icon(
                              selected
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_off_rounded,
                              size: 17,
                              color:
                                  selected
                                      ? AppColors.primary
                                      : AppColors.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed:
                    () =>
                        Navigator.of(context).pop((field: _field, desc: _desc)),
                icon: const Icon(Icons.check_rounded, size: 18),
                label: Text('تطبيق الترتيب', style: TextStyle(fontSize: 12.5)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _directionChip({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color:
              selected
                  ? AppColors.primary.withValues(alpha: 0.12)
                  : AppColors.surfaceSubtle,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15,
              color: selected ? AppColors.primary : AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: selected ? AppColors.primary : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
