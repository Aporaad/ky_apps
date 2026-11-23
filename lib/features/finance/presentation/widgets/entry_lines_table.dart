import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/journal_entry_model.dart';
import '../providers/finance_doc_prefs_provider.dart';
import '../utils/finance_document_tables.dart';

class EntryLinesTable extends StatelessWidget {
  final List<EntryLine> lines;
  final FinanceDocPrefs prefs;
  const EntryLinesTable({super.key, required this.lines, required this.prefs});

  @override
  Widget build(BuildContext context) => FinanceDataTable(
    data: FinanceDocumentTable.entry(lines, subDetails: prefs.showSubDetails),
    fontSize: prefs.fontSize,
  );
}

/// جدول سطور القيد/السند — عرض تصميم ثابت يُلائم عرض الورقة كوحدة واحدة
/// The entry/voucher lines table: one fixed design width, fitted to the sheet as a single unit.
///
/// ── لماذا عرض تصميم؟ لأن `FlexColumnWidth` كان يقسّم عرض الشاشة على عشرة أعمدة، فيصيب
///    العمود 30 بكسل: يُكسر رأس العمود حرفاً حرفاً (وهو ما ظهر في الشاشة)، ويلتف النص
///    سطراً لكل كلمة. هنا لكل عمود عرضه المنطقي الذي يكفي رأسَه وقيمه، والجدول كلّه
///    يتقلّص مع الشاشة بنسبة واحدة، فتظل النِسَب واحدة على الجوال والسطح والطباعة.
/// ── Why a design width? `FlexColumnWidth` divided the viewport by ten columns, leaving about
///    thirty pixels each: the caption broke letter by letter (the screenshot), and every value
///    wrapped into a column of words. Here each column keeps the logical width its caption and
///    values need, and the whole table scales as one unit — identical proportions on a phone, a
///    desktop and the printed sheet.
///
/// ── لا تمرير جانبي ولا صف رأس ثانٍ: الرأس صف واحد بارتفاع ثابت، وكل خانة سطر واحد
///    يتناسب خطّه مع عرضها (`FittedBox.scaleDown`)، فلا كلمة مكسورة ولا حرف مقطوع.
/// ── No sideways scrolling and no second header row: the head is one fixed-height row, and
///    every cell is a single line scaled to its column (`FittedBox.scaleDown`) — no broken word,
///    no clipped letter.
class FinanceDataTable extends StatelessWidget {
  final FinanceDocumentTable data;
  final double fontSize;
  const FinanceDataTable({super.key, required this.data, this.fontSize = 11});

  /// ارتفاع ثابت لصف الرأس — لا يتغيّر مهما كان طول العنوان أو حجم الشاشة
  /// A fixed header height — it never moves with the caption length or the screen size.
  static const double headerHeight = 30;

  /// ارتفاع موحّد لصفوف المتن — الصفوف متساوية كشفّ محاسبي لا كصفحة ويب
  /// One height for every body row — a ledger's rows are equal, not a web page's.
  static const double rowHeight = 26;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final design = data.designWidth;
      final available =
          constraints.maxWidth.isFinite && constraints.maxWidth > 0
              ? constraints.maxWidth
              : design;

      return SizedBox(
        width: available,
        child: FittedBox(
          fit: BoxFit.fitWidth,
          alignment: AlignmentDirectional.topStart,
          child: SizedBox(width: design, child: _table(context, design)),
        ),
      );
    },
  );

  Widget _table(BuildContext context, double design) => Table(
    border: TableBorder.all(color: AppColors.border, width: 0.6),
    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
    columnWidths: {
      for (var i = 0; i < data.columns.length; i++)
        i: FixedColumnWidth(data.columns[i].width),
    },
    children: [
      // الرأس: صف واحد ثابت، لا يلتف ولا يُمَدّ على صفوف
      // The head: one fixed row that never wraps into several lines.
      TableRow(
        decoration: const BoxDecoration(color: AppColors.surfaceSubtle),
        children: [
          for (final column in data.columns)
            _headCell(context, column.label),
        ],
      ),
      for (final (index, row) in data.rows.indexed)
        TableRow(
          decoration: BoxDecoration(
            color: index.isOdd ? AppColors.surfaceSubtle.withValues(alpha: .35) : null,
          ),
          children: [
            for (var i = 0; i < data.columns.length; i++)
              _cell(
                context,
                i < row.length ? FinanceDocumentTable.text(row[i]) : '',
                numeric: data.columns[i].numeric,
              ),
          ],
        ),
    ],
  );

  /// خانة الرأس: سطر واحد يتمدّد بحجمه ليدخل — لا يلتف ولا يُقصّ
  /// A header cell: one line that scales to fit — it neither wraps nor clips.
  Widget _headCell(BuildContext context, String label) => SizedBox(
    height: headerHeight,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          softWrap: false,
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: fontSize * .95,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
            height: 1.1,
          ),
        ),
      ),
    ),
  );

  /// خانة متن: سطر واحد، النص من اليمين والأرقام في الوسط وباتجاه LTR
  /// A body cell: one line, text from the right, figures centred and reading left-to-right.
  Widget _cell(BuildContext context, String value, {required bool numeric}) {
    if (value.trim().isEmpty) return const SizedBox(height: rowHeight);

    return SizedBox(
      height: rowHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment:
              numeric ? Alignment.center : AlignmentDirectional.centerStart,
          child: Text(
            value,
            maxLines: 1,
            softWrap: false,
            textDirection: numeric ? TextDirection.ltr : TextDirection.rtl,
            textAlign: numeric ? TextAlign.center : TextAlign.right,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w500,
              color: AppColors.textPrimary,
              height: 1.15,
            ),
          ),
        ),
      ),
    );
  }
}
