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

/// جدول سطور القيد/السند: كل الأعمدة في عرض الشاشة نفسه، بلا تمرير جانبي
/// The entry/voucher lines table: every column inside the sheet's own width, no sideways scroll.
///
/// ── الجدول كان يفرض حداً أدنى لعرضه فيُخرج الأعمدة إلى شريط تمرير؛ الآن العرض هو عرض
///    الورقة دائماً والخلية تتقلص بما يبقى معها الرقم مقروءاً، لأن كشف القيد يُقرأ كل
///    أعمده معاً أو لا يُقرأ. والتكبير المتاح فوق الورقة يعوّض من يضيق به النص.
/// ── The table used to insist on a minimum width and push columns onto a scrollbar. Its width
///    is now always the sheet's, and each cell shrinks instead. A ledger line is read with all
///    its columns or not at all; pinch zoom covers whoever needs more.
class FinanceDataTable extends StatelessWidget {
  final FinanceDocumentTable data;
  final double fontSize;
  const FinanceDataTable({super.key, required this.data, this.fontSize = 11});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    final width = constraints.maxWidth.isFinite ? constraints.maxWidth : 600.0;
    // الخط يبدأ أصغر حين تضيق الورقة، فتقل نسبة التصغير التي تحتاجها الخلية
    // The font starts smaller on a narrow sheet, so cells need less shrinkage to fit.
    final scale = (width / 620).clamp(0.7, 1.0);

    return SizedBox(
      width: width,
      child: Table(
        border: TableBorder.all(color: AppColors.border),
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        columnWidths: {
          for (var i = 0; i < data.columns.length; i++)
            i: FlexColumnWidth(data.columns[i].weight),
        },
        children: [
          TableRow(decoration: BoxDecoration(color: AppColors.surfaceSubtle), children: [
            for (final column in data.columns)
              _cell(context, column.label, header: true, scale: scale),
          ]),
          for (final row in data.rows)
            TableRow(children: [
              for (var i = 0; i < row.length; i++)
                _cell(
                  context,
                  FinanceDocumentTable.text(row[i]),
                  numeric: data.columns[i].numeric,
                  scale: scale,
                ),
            ]),
        ],
      ),
    );
  });

  Widget _cell(
    BuildContext context,
    String value, {
    bool header = false,
    bool numeric = false,
    double scale = 1,
  }) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
    // `FittedBox` وحده يضمن ألا يخرج نص العمود عن مكانه ولا يظهر شريط تمرير
    // The FittedBox is what guarantees a long account name never leaves its column, and that no
    // scrollbar ever appears: the text is laid out at its natural width and scaled into place.
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: header || numeric ? Alignment.center : AlignmentDirectional.centerStart,
      child: Text(
        value,
        maxLines: 1,
        softWrap: false,
        textAlign: header || numeric ? TextAlign.center : TextAlign.start,
        textDirection: numeric ? TextDirection.ltr : null,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          fontSize: fontSize * scale,
          fontWeight: header ? FontWeight.bold : FontWeight.normal,
          color: AppColors.textPrimary,
        ),
      ),
    ),
  );
}
