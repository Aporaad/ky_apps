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

/// جدول سطور القيد/السند: كل الأعمدة داخل عرض الورقة، والنص يلتف ولا يُقطع
/// The entry/voucher lines table: every column inside the sheet's own width, and text that
/// wraps rather than being sliced.
///
/// ── لا تمرير جانبي ولا قصّ: عمود النص يلتف داخل خليته فتنمو الخلية بدل أن يخرج العمود
///    من الشاشة أو تُقطع حروفه، والأرقام تبقى في سطر واحد لأن `FittedBox` يصغّرها بلا
///    اقتطاع. الخط والحشو أكبر من السابق: كشف محاسبي لا يُقرأ أصغر من هذا.
/// ── Neither a sideways scrollbar nor clipped glyphs: a text column wraps inside its own cell,
///    so the row grows instead of the column leaving the screen or its letters being cut.
///    Figures stay on one line, where `FittedBox` shrinks them without clipping. The face and
///    the padding are larger than before — an accounting register is not read smaller.
class FinanceDataTable extends StatelessWidget {
  final FinanceDocumentTable data;
  final double fontSize;
  const FinanceDataTable({super.key, required this.data, this.fontSize = 11});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    final width = constraints.maxWidth.isFinite ? constraints.maxWidth : 600.0;
    // الخط يتدرج مع عرض الورقة ولا يهزل: القابل للقراءة أهم من الصف المضغوط
    // The face scales with the sheet but never below a readable floor: legible beats compact.
    final scale = (width / 560).clamp(0.85, 1.1);

    return Table(
      border: TableBorder.all(color: AppColors.border),
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      columnWidths: {
        for (var i = 0; i < data.columns.length; i++)
          i: FlexColumnWidth(data.columns[i].weight),
      },
      children: [
        TableRow(
          decoration: const BoxDecoration(color: AppColors.surfaceSubtle),
          children: [
            for (final column in data.columns)
              _cell(context, column.label, header: true, scale: scale),
          ],
        ),
        for (final row in data.rows)
          TableRow(
            children: [
              for (var i = 0; i < row.length; i++)
                _cell(
                  context,
                  FinanceDocumentTable.text(row[i]),
                  numeric: data.columns[i].numeric,
                  scale: scale,
                ),
            ],
          ),
      ],
    );
  });

  Widget _cell(
    BuildContext context,
    String value, {
    bool header = false,
    bool numeric = false,
    double scale = 1,
  }) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
      // رأس الجدول أوضح قليلاً من المتن لتمييز الأعمدة من نظرة واحدة
      // A slightly heavier header face, so the columns separate at a glance.
      fontSize: fontSize * scale * (header ? 0.95 : 1.05),
      fontWeight: header ? FontWeight.w700 : FontWeight.normal,
      color: AppColors.textPrimary,
      height: 1.35,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
      child:
          numeric
              // رقم في سطر واحد يصغر بحسب مكانه — لا يُقتطع منه شيء
              ? FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.center,
                child: Text(
                  value,
                  maxLines: 1,
                  softWrap: false,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.ltr,
                  style: style,
                ),
              )
              // نص يلتف داخل خليته: لا شريط تمرير ولا حرف مقطوع
              : Text(value, softWrap: true, textAlign: header ? TextAlign.center : TextAlign.end, style: style),
    );
  }
}
