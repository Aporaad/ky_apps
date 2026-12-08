import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/sales_parse.dart';
import '../../data/models/sales_report_model.dart';

/// شبكة بطاقات الإحصاءات العلوية للتقرير — تتكيّف مع عرض الشاشة ومساحة كل بطاقة دون قص أي نص.
/// The report's headline stat-card grid — adapts proportionally to screen/tile size without clipping text.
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
        label: 'قيمة المردود',
        value: salesNumber(summary.returnsTotal),
        color: AppColors.error,
        icon: Icons.money_off_rounded,
      ),
      (
        label: 'الإجمالي',
        value: salesNumber(summary.total),
        color: AppColors.textSecondary,
        icon: Icons.numbers_rounded,
      ),
      (
        label: 'الخصم',
        value: salesNumber(summary.discount),
        color: AppColors.warning,
        icon: Icons.local_offer_rounded,
      ),
      (
        label: 'الصافي بعد الخصم',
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
        label: 'الصافي بعد المردودات',
        value: salesNumber(summary.netAfterReturns),
        color: AppColors.info,
        icon: Icons.query_stats_rounded,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final cross =
            width < 600
                ? 3
                : width < 960
                ? 4
                : 5;
        const double spacing = 6;
        final tileWidth = (width - (cross - 1) * spacing) / cross;
        final tileHeight = (tileWidth * 0.56).clamp(54.0, 92.0);
        final hPad = (tileWidth * 0.075).clamp(6.0, 12.0);
        final vPad = (tileHeight * 0.10).clamp(4.0, 8.0);
        final iconSize = (tileWidth * 0.11).clamp(11.5, 16.5);
        final labelSize = (tileWidth * 0.09).clamp(9.5, 13.0);
        final valueSize = (tileWidth * 0.125).clamp(12.5, 18.0);

        return GridView.builder(
          itemCount: tiles.length,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cross,
            mainAxisSpacing: spacing,
            crossAxisSpacing: spacing,
            mainAxisExtent: tileHeight,
          ),
          itemBuilder: (_, i) {
            final t = tiles[i];
            return _tile(
              label: t.label,
              value: t.value,
              color: t.color,
              icon: t.icon,
              hPad: hPad,
              vPad: vPad,
              iconSize: iconSize,
              labelSize: labelSize,
              valueSize: valueSize,
            );
          },
        );
      },
    );
  }

  Widget _tile({
    required String label,
    required String value,
    required Color color,
    required IconData icon,
    required double hPad,
    required double vPad,
    required double iconSize,
    required double labelSize,
    required double valueSize,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: iconSize, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontSize: labelSize,
                      height: 1.15,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontSize: valueSize,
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
