import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// جدول بيانات مستجيب للاستعراض والطباعة على الشاشة: تمرير أفقي + خلية `FittedBox`.
/// A responsive data table for the on-screen view: horizontal scroll + FittedBox cells.
///
/// لا يُخفى أي عمود ولا يُقص أي نص: العمود يأخذ حدّه الأدنى والتمرير الأفقي يضمن
/// ظهور كل المحتوى مهما كثر. الترويسة ثابتة أعلى الجدول.
/// Nothing is hidden or clipped: each column keeps a minimum width and the horizontal scroll
/// guarantees all content shows however wide it gets. The header stays pinned above.
class SalesDataTable extends StatelessWidget {
  /// ترويسة الأعمدة بالترتيب المنطقي (يمين←يسار في العرض العربي).
  /// Column captions in logical order (right→left in the Arabic layout).
  final List<String> columns;

  /// صفوف نصية بأعداد تطابق [columns]. / text rows matching [columns].
  final List<List<String>> rows;

  /// محاذاة كل عمود: true لليمين (نصوص)، false للوسط (أرقام). null = تلقائي.
  /// Per-column alignment: true = right (text), false = center (numbers).
  final List<bool>? rightAlign;

  const SalesDataTable({
    super.key,
    required this.columns,
    required this.rows,
    this.rightAlign,
  });

  static const double _minColumnWidth = 88;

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
          final needed = columns.length * _minColumnWidth;

          // ── عرض الصف يجب أن يكون صلباً ومحدداً لا لانهائياً: الصفوف تستخدم `Expanded`
          //    وداخل تمرير أفقي تكون قيود العرض لانهائية، فتفشل الخلايا في التخطيط
          //    وتتجمد الشاشة في عاصفة استثناءات — لأنه السبب في تجمد شاشات الاستعراض والتقارير.
          // ── The row width must be solid and finite, never infinite: the rows use `Expanded`,
          //    and inside a horizontal scroll the incoming width is unbounded, so the cells
          //    never lay out and the screen freezes in an exception storm — that was the crash
          //    behind the view and reports screens.
          final viewport = constraints.maxWidth.isFinite ? constraints.maxWidth : needed;
          final rowWidth = viewport >= needed ? viewport : needed;

          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: rowWidth,
              child: Column(
                children: [
                  _row(cells: columns, header: true),
                  if (rows.isEmpty)
                    _row(cells: ['لا توجد أصناف مسجّلة'], header: false, single: true)
                  else
                    for (var i = 0; i < rows.length; i++)
                      _row(cells: rows[i], header: false, striped: i.isOdd),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _row({
    required List<String> cells,
    required bool header,
    bool striped = false,
    bool single = false,
  }) {
    return Container(
      color: header
          ? AppColors.primary.withValues(alpha: 0.08)
          : striped
          ? AppColors.surfaceSubtle
          : AppColors.surface,
      child: Row(
        children: [
          for (var c = 0; c < cells.length; c++)
            Expanded(
              child: single
                  ? _cell(cells[c], header: header, center: true)
                  : _cell(
                      cells[c],
                      header: header,
                      right: rightAlign == null ? c == 1 : rightAlign![c],
                    ),
            ),
        ],
      ),
    );
  }

  Widget _cell(String text, {required bool header, bool right = false, bool center = false}) {
    return Container(
      constraints: const BoxConstraints(minHeight: 34, minWidth: _minColumnWidth),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: header
          ? const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border)))
          : null,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: right
            ? Alignment.centerRight
            : center
            ? Alignment.center
            : Alignment.center,
        child: Text(
          text.isEmpty ? '—' : text,
          maxLines: 1,
          textAlign: right ? TextAlign.right : TextAlign.center,
          style: TextStyle(
            fontSize: header ? 11 : 11.5,
            fontWeight: header ? FontWeight.bold : FontWeight.w600,
            color: header ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
