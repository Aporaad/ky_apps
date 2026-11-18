import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/widgets/report_letterhead_branding.dart';
import '../../../../core/widgets/report_signature_footer.dart';

/// ورقة مستند المشتريات على الشاشة — ترويسة وتذييل رسميان ونفس ترتيب المطبوع
/// The purchase document sheet on screen — official letterhead and footer, same order as print.
///
/// ── لماذا ورقة واحدة للفاتورة والمردود؟ لأن ما يراه المستخدم وما يُطبع يجب أن يكونا وجهين
///    لمستند واحد؛ اختلاف الترتيب بينهما يجعل الأرقام غير قابلة للمقابلة.
/// ── Why one sheet for invoice and return: what is viewed and what is printed must be two faces
///    of one document; a different order makes the figures impossible to reconcile.
class PurchaseDocumentSheet extends StatelessWidget {
  const PurchaseDocumentSheet({
    super.key,
    required this.letterhead,
    required this.title,
    required this.metaChips,
    required this.children,
    this.keeper = ReportSignatureFooter.storekeeper,
    this.compact = false,
  });

  final ReportLetterheadInfo letterhead;
  final String title;

  /// شارات تعريفية تحت العنوان (التاريخ/النوع/الفرع) — سطر واحد مضغوط
  /// Identity chips under the title (date/type/branch) — one compact line.
  final List<String> metaChips;

  final List<Widget> children;

  /// خانة الوسط في التذييل: أمين المخزن لمستندات المشتريات
  /// The middle signature slot: the storekeeper for purchase documents.
  final String keeper;

  /// وضع مضغوط لعرض الجوال — هوامش وخطوط أصغر بلا حذف أي حقل
  /// A compact mode for phones — smaller margins and type, no field dropped.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final padding = compact ? 10.0 : 16.0;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: EdgeInsets.all(padding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReportLetterheadBranding(info: letterhead, logoHeight: compact ? 44 : 56),
          const SizedBox(height: 6),
          const Divider(height: 1, thickness: 0.8, color: Color(0xFF9CA3AF)),
          const SizedBox(height: 6),
          Text(
            title,
            textAlign: TextAlign.center,
            softWrap: true,
            style: TextStyle(
              fontSize: compact ? 12.5 : 15,
              fontWeight: FontWeight.w900,
              color: Colors.black,
            ),
          ),
          if (metaChips.isNotEmpty) ...[
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 2,
              children: [
                for (final chip in metaChips)
                  Text(
                    chip,
                    style: TextStyle(
                      fontSize: compact ? 9 : 10,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          ...children,
          const SizedBox(height: 4),
          ReportSignatureFooter(keeper: keeper),
        ],
      ),
    );
  }
}

/// عنصر حقل واحد في شبكة المستند
/// One field item in the document grid.
class PurchaseInfoItem {
  const PurchaseInfoItem(
    this.label,
    this.value, {
    this.emphasize = false,
    this.span = false,
  });

  final String label;
  final String value;
  final bool emphasize;

  /// يمتد على السطر كاملاً (البيان مثلاً)
  /// Spans the whole line (the note, for instance).
  final bool span;
}

/// شبكة حقول المستند: ثلاثة حقول في السطر دائماً لتقليل الارتفاع
/// The document's field grid: always three per line to keep the sheet short.
///
/// ── لماذا ثلاثة ثابتة؟ لأن التبديل بين عمود وعمودين وثلاثة حسب العرض كان يضاعف ارتفاع
///    الورقة على الجوال، وهو أول ما شكا منه المستخدم.
/// ── Why fixed at three? Switching between one, two and three columns by width doubled the
///    sheet's height on phones — the very complaint this layout answers.
class PurchaseInfoGrid extends StatelessWidget {
  const PurchaseInfoGrid({super.key, required this.items, this.compact = false});

  final List<PurchaseInfoItem> items;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    var pending = <PurchaseInfoItem>[];

    for (final item in items) {
      if (item.span) {
        if (pending.isNotEmpty) {
          rows.add(_buildRow(pending));
          pending = <PurchaseInfoItem>[];
        }
        rows.add(_buildSpan(item));
        continue;
      }

      pending.add(item);

      if (pending.length == 3) {
        rows.add(_buildRow(pending));
        pending = <PurchaseInfoItem>[];
      }
    }

    if (pending.isNotEmpty) rows.add(_buildRow(pending));

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border, width: 0.8),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(children: rows),
    );
  }

  Widget _buildRow(List<PurchaseInfoItem> rowItems) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < rowItems.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: _field(rowItems[i])),
          ],
          // الخانتان الفارغتان تحفظان محاذاة الأعمدة في السطر الناقص
          // Empty slots keep the columns aligned on a short row.
          for (var i = rowItems.length; i < 3; i++) ...[
            const SizedBox(width: 8),
            const Expanded(child: SizedBox.shrink()),
          ],
        ],
      ),
    );
  }

  Widget _buildSpan(PurchaseInfoItem item) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: _field(item),
    );
  }

  Widget _field(PurchaseInfoItem item) {
    final labelStyle = TextStyle(fontSize: 8.5, color: AppColors.textSecondary, height: 1.2);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(item.label, style: labelStyle, softWrap: true),
        const SizedBox(height: 1),
        Text(
          item.value.trim().isEmpty ? '—' : item.value,
          softWrap: true,
          style: TextStyle(
            fontSize: item.emphasize ? (compact ? 10.5 : 11.5) : (compact ? 9.5 : 10.5),
            fontWeight: item.emphasize ? FontWeight.w800 : FontWeight.w600,
            color: Colors.black,
            height: 1.3,
          ),
        ),
      ],
    );
  }
}

/// عمود في جدول المستند الثابت
/// One column in the document's fixed table.
class PurchaseSheetColumn {
  const PurchaseSheetColumn(this.label, this.flex, {this.numeric = false});

  final String label;
  final int flex;
  final bool numeric;
}

/// جدول سطور المستند: كل الأعمدة ظاهرة دائماً بلا تمرير جانبي
/// The document's line table: every column visible always, with no horizontal scrolling.
///
/// ── كيف تُعرض سبعة أعمدة على 360px؟ بالنِسَب لا بالتمرير: كل عمود يأخذ جزءاً من العرض
///    نفسه، والقيمة الرقمية تتقلّص بـ`FittedBox` بدل أن تُقصّ أو تُخفى. التمرير الجانبي كان
///    يخفي نصف الجدول عن المستخدم على الجوال، وهو ما طُلب إزالته.
/// ── How do seven columns fit 360 px? By ratios, not scrolling: each column takes a share of the
///    same width and a figure shrinks through FittedBox instead of being clipped or hidden.
///    Horizontal scrolling used to hide half the table on a phone — exactly what was removed.
class PurchaseFixedTable extends StatelessWidget {
  const PurchaseFixedTable({
    super.key,
    required this.columns,
    required this.rows,
    this.compact = false,
  });

  final List<PurchaseSheetColumn> columns;
  final List<List<String>> rows;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border, width: 0.8),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        children: [
          Container(
            color: const Color(0xFFD4A853),
            padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 3),
            child: _row(
              [for (final column in columns) column.label],
              header: true,
            ),
          ),
          for (var i = 0; i < rows.length; i++)
            Container(
              color: i.isOdd ? const Color(0xFFF9FAFB) : null,
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 3),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.divider)),
              ),
              child: _row(rows[i]),
            ),
        ],
      ),
    );
  }

  Widget _row(List<String> cells, {bool header = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        for (var i = 0; i < columns.length; i++)
          Expanded(
            flex: columns[i].flex,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1.5),
              child: header
                  ? Text(
                      columns[i].label,
                      textAlign: TextAlign.center,
                      softWrap: true,
                      style: TextStyle(
                        fontSize: compact ? 8 : 9,
                        fontWeight: FontWeight.w900,
                        color: Colors.black,
                        height: 1.15,
                      ),
                    )
                  : Align(
                      alignment: columns[i].numeric
                          ? Alignment.centerLeft
                          : Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: columns[i].numeric
                            ? Alignment.centerLeft
                            : Alignment.centerRight,
                        child: Text(
                          cells.length > i && cells[i].trim().isNotEmpty
                              ? cells[i]
                              : '—',
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: compact ? 9 : 10,
                            height: 1.2,
                            color: Colors.black,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
            ),
          ),
      ],
    );
  }
}

/// شريط مجاميع المستند في صف واحد
/// The document's totals bar in a single row.
class PurchaseTotalsBar extends StatelessWidget {
  const PurchaseTotalsBar({super.key, required this.items, this.compact = false});

  final List<(String, String, bool)> items;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        border: Border.all(color: AppColors.border, width: 0.8),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              Container(width: 0.5, height: 24, color: AppColors.border),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    items[i].$1,
                    textAlign: TextAlign.center,
                    softWrap: true,
                    style: TextStyle(
                      fontSize: compact ? 8 : 9,
                      color: items[i].$3 ? AppColors.info : AppColors.textSecondary,
                      fontWeight: items[i].$3 ? FontWeight.w800 : FontWeight.w600,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      items[i].$2,
                      style: TextStyle(
                        fontSize: items[i].$3 ? (compact ? 11 : 12.5) : (compact ? 9.5 : 10.5),
                        fontWeight: FontWeight.w900,
                        color: items[i].$3 ? AppColors.info : Colors.black,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
