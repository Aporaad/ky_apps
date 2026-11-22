import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// جدول بيانات يعرض كل أعمدته داخل عرض الشاشة دائماً — بلا تمرير جانبي إطلاقاً.
/// A data table whose columns always fit the available width — no horizontal scrolling.
///
/// ── قاعدة مثبتة: مهما ضاقت الشاشة تُوزَّع الأعمدة على العرض المتاح بأكمله، والنصوص
///    تتقلص عبر `FittedBox(scaleDown)` فلا يُقص حرف ولا يُخفى عمود — الأوزان النسبية
///    تجعل عمود الأسماء أعرض من أعمدة الأرقام.
/// ── Pinned rule: however narrow the screen, the columns share the whole available width,
///    and texts shrink via `FittedBox(scaleDown)` so no character is clipped and no column
///    is hidden — the relative weights keep the names column wider than the number columns.
class SalesDataTable extends StatelessWidget {
  /// ترويسة الأعمدة بالترتيب المنطقي (يمين←يسار في العرض العربي).
  /// Column captions in logical order (right→left in the Arabic layout).
  final List<String> columns;

  /// صفوف نصية بأعداد تطابق [columns]. / text rows matching [columns].
  final List<List<String>> rows;

  /// سطر الخلاصة السفلي (اختياري) — يُعرض بخط عريض وتمييز خفيف.
  /// Optional footer summary row — displayed bold with subtle emphasis.
  final List<String>? footer;

  /// محاذاة كل عمود: true لليمين (نصوص)، false للوسط (أرقام). null = تلقائي.
  /// Per-column alignment: true = right (text), false = center (numbers).
  final List<bool>? rightAlign;

  /// أوزان الأعمدة النسبية (اختيارية) — عمود الأسماء يأخذ وزناً أكبر.
  /// Optional relative column weights — the names column takes a larger share.
  final List<double>? flexes;

  const SalesDataTable({
    super.key,
    required this.columns,
    required this.rows,
    this.footer,
    this.rightAlign,
    this.flexes,
  });

  /// أقل عرض احتياطي عند غياب قيود عرض محددة (نظرياً لا يحدث داخل البطاقات).
  /// A fallback width when no finite width constraint reaches us (never inside cards).
  static const double _fallbackColumnWidth = 72;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // كل الأعمدة تتقاسم العرض المتاح بالكامل — بلا تمرير جانبي مهما ضاقت الشاشة.
          // All columns share the whole available width — no side scroll however narrow.
          final fallback = columns.length * _fallbackColumnWidth;
          final tableWidth = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : fallback;

          return SizedBox(
            width: tableWidth,
            child: Column(
              children: [
                _row(cells: columns, header: true),
                if (rows.isEmpty)
                  _row(cells: ['لا توجد أصناف مسجّلة'], header: false, single: true)
                else
                  for (var i = 0; i < rows.length; i++)
                    _row(cells: rows[i], header: false, striped: i.isOdd),
                if (footer != null && footer!.isNotEmpty)
                  _row(cells: footer!, header: false, isFooter: true),
              ],
            ),
          );
        },
      ),
    );
  }

  /// وزن العمود — الأعمدة غير الموزونة تتقاسم ما تبقى بالتساوي.
  /// The column's flex weight — unweighted columns share the rest equally.
  double _weight(int index) {
    final weights = flexes;
    if (weights == null || index >= weights.length) return 1;
    return weights[index] <= 0 ? 0.1 : weights[index];
  }

  Widget _row({
    required List<String> cells,
    required bool header,
    bool striped = false,
    bool single = false,
    bool isFooter = false,
  }) {
    // دمج لون الخلفية والحواف في decoration واحدة لتفادي تعارض color + decoration.
    // Merge background color and borders in a single decoration to avoid color+decoration clash.
    final Color bg = header
        ? AppColors.primary.withValues(alpha: 0.08)
        : isFooter
            ? AppColors.primary.withValues(alpha: 0.06)
            : striped
                ? AppColors.surfaceSubtle
                : AppColors.surface;

    final decoration = isFooter
        ? BoxDecoration(
            color: bg,
            border: const Border(top: BorderSide(color: AppColors.border, width: 1.2)),
          )
        : BoxDecoration(color: bg);

    return Container(
      decoration: decoration,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var c = 0; c < cells.length; c++)
              Expanded(
                // الوزن يُضرب في 100 لتحويله إلى flex صحيح دون فقدان النسب العشرية.
                // The weight is scaled by 100 into an integer flex without losing decimals.
                flex: single ? 100 : (_weight(c) * 100).round(),
                child: single
                    ? _cell(cells[c], header: header, center: true)
                    : _cell(
                        cells[c],
                        header: header,
                        isFooter: isFooter,
                        right: rightAlign == null ? c == 1 : rightAlign![c],
                      ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _cell(
    String text, {
    required bool header,
    bool isFooter = false,
    bool right = false,
    bool center = false,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 32),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
      decoration: header
          ? const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border)))
          : null,
      // رأس العمود يلتف على كلماته بدل ضغطه أفقياً حتى يبقى مقروءاً على الجوال.
      // A column header wraps at its words instead of being squeezed horizontally, so it
      // stays legible on a phone.
      child: header
          // سطر واحد دائماً؛ عند ضيق المساحة يتغيّر حجم الخط فقط ولا ينقسم الصف.
          // Always one line: under a narrow width only the font size changes; no wrap.
          ? FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.center,
              child: Text(
                text.isEmpty ? '—' : text,
                softWrap: false,
                maxLines: 1,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10,
                  height: 1.2,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            )
          : right
              // عمود النص (اسم الصنف/العميل) يلتف على سطرين بحجم مقروء.
              // The text column (item/customer name) wraps on two lines at a readable size.
              ? Text(
                  text.isEmpty ? '—' : text,
                  softWrap: true,
                  maxLines: 2,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: isFooter ? 11 : 10.5,
                    height: 1.35,
                    fontWeight: isFooter ? FontWeight.bold : FontWeight.w600,
                    color: isFooter ? AppColors.primary : AppColors.textSecondary,
                  ),
                )
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.center,
                  child: Text(
                    text.isEmpty ? '—' : text,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: isFooter ? 11 : 11,
                      fontWeight: isFooter ? FontWeight.bold : FontWeight.w600,
                      color: isFooter ? AppColors.primary : AppColors.textSecondary,
                    ),
                  ),
                ),
    );
  }
}
