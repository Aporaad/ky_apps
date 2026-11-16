import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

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
];

Color salesSliceColor(int index) => _palette[index % _palette.length];

/// رسم دائري (دونات) للنسب: شرائح بألوان متسلسلة + مفتاح جانبي.
/// A donut chart of proportions: sequential-color slices with a legend beside them.
class SalesDonutChart extends StatelessWidget {
  final List<({String label, double value})> slices;

  const SalesDonutChart({super.key, required this.slices});

  @override
  Widget build(BuildContext context) {
    final total = slices.fold<double>(0, (sum, s) => sum + s.value);

    if (total <= 0) {
      return const SizedBox(
        height: 120,
        child: Center(
          child: Text('لا بيانات',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
        ),
      );
    }

    return Row(
      children: [
        SizedBox(
          width: 120,
          height: 120,
          child: CustomPaint(
            painter: _DonutPainter(
              fractions: [for (final s in slices) s.value / total],
              colors: [for (var i = 0; i < slices.length; i++) salesSliceColor(i)],
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              for (var i = 0; i < slices.length; i++)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: salesSliceColor(i),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        '${slices[i].label} · ${(slices[i].value / total * 100).round()}%',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ],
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
    final paint = Paint()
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

/// رسم أعمدة أفقية للمقارنة (أعلى الأصناف/العملاء) — كل سطر بارٌ نسبي وأقصرها واضح.
/// A horizontal bar chart for comparison (top items/customers) — each row a relative bar.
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
        child: Text('لا بيانات',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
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
                  width: 110,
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
                      final fraction = (bars[i].value / effectiveMax).clamp(0.0, 1.0);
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
                  width: 60,
                  child: Text(
                    format(bars[i].value),
                    textAlign: TextAlign.left,
                    style: const TextStyle(
                        fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
