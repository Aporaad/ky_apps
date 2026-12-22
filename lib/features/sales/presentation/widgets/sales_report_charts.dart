import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/sales_parse.dart';
import '../../data/models/sales_report_model.dart';

/// رسوم بيانية مرسومة بـ `CustomPainter` بألوان التطبيق — بلا أي حزمة رسوم جديدة.
/// Charts drawn with CustomPainter using the app palette — no new chart package.

/// لون تسلسلي ثابت من لوحة التطبيق للمقولات المتعددة.
/// A fixed sequence of app-palette colors for multiple slices.
const List<Color> _palette = [
  Color(0xFF7C2D12), // primary-ish brown (AppColors.primary default seed)
  Color(0xFF0F766E), // accent teal
  Color(0xFF3B82F6), // info
  Color(0xFFF59E0B), // warning
  Color(0xFF10B981), // success
  Color(0xFFEF4444), // error
  Color(0xFF8B5CF6), // purple
  Color(0xFFEC4899), // pink
];

Color salesSliceColor(int index) => _palette[index % _palette.length];

/// رسم دائري (دونات) للنسب: شرائح بألوان متسلسلة + مفتاح جانبي أو سفلي في الوضع المدمج.
/// A donut chart of proportions: sequential-color slices with a side or bottom legend.
class SalesDonutChart extends StatelessWidget {
  final List<({String label, double value})> slices;
  final bool compact;

  const SalesDonutChart({
    super.key,
    required this.slices,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final total = slices.fold<double>(0, (sum, s) => sum + s.value);

    if (total <= 0) {
      return SizedBox(
        height: compact ? 100 : 120,
        child: const Center(
          child: Text(
            'لا بيانات',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
        ),
      );
    }

    final donut = SizedBox(
      width: compact ? 84 : 120,
      height: compact ? 84 : 120,
      child: CustomPaint(
        painter: _DonutPainter(
          fractions: [for (final s in slices) s.value / total],
          colors: [for (var i = 0; i < slices.length; i++) salesSliceColor(i)],
        ),
      ),
    );

    final legend = Wrap(
      spacing: compact ? 8 : 12,
      runSpacing: compact ? 4 : 6,
      children: [
        for (var i = 0; i < slices.length; i++)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: compact ? 8 : 10,
                height: compact ? 8 : 10,
                decoration: BoxDecoration(
                  color: salesSliceColor(i),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  '${slices[i].label} · ${(slices[i].value / total * 100).round()}%',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: compact ? 10 : 11),
                ),
              ),
            ],
          ),
      ],
    );

    if (compact) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [donut, const SizedBox(height: 10), legend],
      );
    }

    return Row(
      children: [donut, const SizedBox(width: 16), Expanded(child: legend)],
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<double> fractions;
  final List<Color> colors;

  _DonutPainter({required this.fractions, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = math.min(size.width, size.height) / 2;
    final stroke = radius * 0.42;
    final paint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke;

    var start = -math.pi / 2;
    for (var i = 0; i < fractions.length; i++) {
      final sweep = fractions[i] * 2 * math.pi;
      paint.color = colors[i];
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - stroke / 2),
        start,
        sweep,
        false,
        paint,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.fractions != fractions || old.colors != colors;
}

/// رسم أعمدة أفقية للمقارنة (الفترات الزمنية / العملاء) — كل سطر بارٌ نسبي وأقصرها واضح.
/// A horizontal bar chart for comparison — each row a relative bar.
class SalesBarChart extends StatelessWidget {
  final List<({String label, double value})> bars;
  final String Function(double) format;

  const SalesBarChart({
    super.key,
    required this.bars,
    this.format = _defaultFormat,
  });

  static String _defaultFormat(double v) {
    if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(1)}K';
    return v.toStringAsFixed(0);
  }

  @override
  Widget build(BuildContext context) {
    if (bars.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: Text(
          'لا بيانات',
          style: TextStyle(color: AppColors.textMuted, fontSize: 12),
        ),
      );
    }
    final max = bars.map((b) => b.value).reduce(math.max);
    final effectiveMax = max <= 0 ? 1.0 : max;

    return Column(
      children: [
        for (var i = 0; i < bars.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                SizedBox(
                  width: 96,
                  child: Text(
                    bars[i].label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: LayoutBuilder(
                    builder: (ctx, c) {
                      final fraction = (bars[i].value / effectiveMax).clamp(
                        0.0,
                        1.0,
                      );
                      return Stack(
                        children: [
                          Container(
                            height: 18,
                            decoration: BoxDecoration(
                              color: AppColors.surfaceSubtle,
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                          FractionallySizedBox(
                            widthFactor: fraction,
                            child: Container(
                              height: 18,
                              decoration: BoxDecoration(
                                color: salesSliceColor(i),
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 68,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      format(bars[i].value),
                      textAlign: TextAlign.left,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// رسم أعلى الأصناف مبيعاً:
/// - يعرض عدد المبيعات ضمن شريط الكمية.
/// - يعرض 10 أصناف في الشاشة مع تمرير داخلي لبقية الأصناف داخل مساحة القسم فقط.
/// - يضبط مساحات وخطوط النصوص لتظهر كاملة بدون قص أو إخفاء.
class SalesTopItemsChart extends StatefulWidget {
  final List<SalesReportRank> items;
  final String Function(double) format;

  const SalesTopItemsChart({
    super.key,
    required this.items,
    required this.format,
  });

  @override
  State<SalesTopItemsChart> createState() => _SalesTopItemsChartState();
}

class _SalesTopItemsChartState extends State<SalesTopItemsChart> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: Text(
          'لا بيانات',
          style: TextStyle(color: AppColors.textMuted, fontSize: 12),
        ),
      );
    }

    final maxVal = widget.items.map((b) => b.value).reduce(math.max);
    final effectiveMax = maxVal <= 0 ? 1.0 : maxVal;

    // ارتفاع يكفي لعرض 10 أصناف تقريباً مع السماح بالتمرير لبقية الأصناف داخل القسم فقط.
    const double rowHeight = 40;
    final visibleRows = math.min(widget.items.length, 10);
    final viewportHeight = visibleRows * rowHeight;

    return SizedBox(
      height: viewportHeight,
      child: Scrollbar(
        controller: _scrollController,
        thumbVisibility: widget.items.length > 10,
        child: ListView.builder(
          controller: _scrollController,
          itemCount: widget.items.length,
          padding: EdgeInsets.zero,
          itemBuilder: (context, i) {
            final item = widget.items[i];
            final fraction = (item.value / effectiveMax).clamp(0.0, 1.0);
            final countLabel = salesNumber(
              item.qty > 0 ? item.qty : item.count.toDouble(),
            );

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    flex: 3,
                    child: Text(
                      item.label,
                      softWrap: true,
                      maxLines: 2,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 4,
                    child: Stack(
                      alignment: Alignment.centerRight,
                      children: [
                        Container(
                          height: 22,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceSubtle,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        FractionallySizedBox(
                          widthFactor: fraction,
                          child: Container(
                            height: 22,
                            decoration: BoxDecoration(
                              color: salesSliceColor(i).withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              countLabel,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                                color:
                                    fraction > 0.45
                                        ? Colors.white
                                        : AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 64,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        widget.format(item.value),
                        textAlign: TextAlign.left,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 5),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
