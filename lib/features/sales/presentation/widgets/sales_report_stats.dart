import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/sales_parse.dart';
import '../../data/models/sales_report_model.dart';

/// شبكة بطاقات الإحصاءات العلوية للتقرير — بحجم مدمج مع بطاقة قيمة المردود.
/// The report's headline stat-card grid — compact cards including returns value.
class SalesReportStats extends StatelessWidget {
  final SalesReportSummary summary;

  const SalesReportStats({super.key, required this.summary});

  @override
  Widget build(BuildContext context) {
    final tiles = <({String label, String value, Color color, IconData icon})>[
      (
        label: 'الفواتير',
        value: '${summary.billsCount}',
        color: AppColors.primary,
        icon: Icons.receipt_long_rounded,
      ),
      (
        label: 'المردودات',
        value: '${summary.returnsCount}',
        color: AppColors.error,
        icon: Icons.assignment_return_rounded,
      ),
      (
        label: 'الإجمالي',
        value: salesNumber(summary.total),
        color: AppColors.textSecondary,
        icon: Icons.numbers_rounded,
      ),
      (
        label: 'قيمة المردود',
        value: salesNumber(summary.returnsTotal),
        color: AppColors.error,
        icon: Icons.money_off_rounded,
      ),
      (
        label: 'الخصم',
        value: salesNumber(summary.discount),
        color: AppColors.warning,
        icon: Icons.local_offer_rounded,
      ),
      (
        label: 'الصافي',
        value: salesNumber(summary.net),
        color: AppColors.accent,
        icon: Icons.account_balance_wallet_rounded,
      ),
      // (
      //   label: 'المدفوع',
      //   value: salesNumber(summary.paid),
      //   color: AppColors.success,
      //   icon: Icons.payments_rounded,
      // ),
      // (
      //   label: 'المتبقي',
      //   value: salesNumber(summary.remaining),
      //   color: AppColors.error,
      //   icon: Icons.pending_actions_rounded,
      // ),
      (
        label: 'صافي بعد المردودات',
        value: salesNumber(summary.netAfterReturns),
        color: AppColors.info,
        icon: Icons.query_stats_rounded,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final cross =
            constraints.maxWidth < 520
                ? 3
                : constraints.maxWidth < 900
                ? 4
                : 5;
        return GridView.builder(
          itemCount: tiles.length,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cross,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            mainAxisExtent: 58,
          ),
          itemBuilder: (_, i) {
            final t = tiles[i];
            return _tile(t.label, t.value, t.color, t.icon);
          },
        );
      },
    );
  }

  Widget _tile(String label, String value, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 12, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: const TextStyle(
                    fontSize: 9.5,
                    height: 1.15,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.15,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
