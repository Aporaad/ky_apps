import 'dart:math' as math;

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

/// The fixed inner width prevents unbounded Expanded/Table layout inside horizontal scroll.
class FinanceDataTable extends StatelessWidget {
  final FinanceDocumentTable data;
  final double fontSize;
  const FinanceDataTable({super.key, required this.data, this.fontSize = 11});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    final minWidth = data.columns.fold<double>(0, (sum, column) => sum + 85 * column.weight);
    final width = math.max(minWidth, constraints.maxWidth.isFinite ? constraints.maxWidth : minWidth);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: width,
        child: Table(
          border: TableBorder.all(color: AppColors.border),
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          columnWidths: {for (var i = 0; i < data.columns.length; i++) i: FlexColumnWidth(data.columns[i].weight)},
          children: [
            TableRow(decoration: BoxDecoration(color: AppColors.surfaceSubtle), children: [
              for (final column in data.columns) _cell(context, column.label, header: true),
            ]),
            for (final row in data.rows)
              TableRow(children: [
                for (var i = 0; i < row.length; i++)
                  _cell(context, FinanceDocumentTable.text(row[i]), numeric: data.columns[i].numeric),
              ]),
          ],
        ),
      ),
    );
  });

  Widget _cell(BuildContext context, String value, {bool header = false, bool numeric = false}) {
    final text = Text(value, softWrap: true,
      textAlign: header || numeric ? TextAlign.center : TextAlign.start,
      textDirection: numeric ? TextDirection.ltr : null,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        fontSize: fontSize,
        fontWeight: header ? FontWeight.bold : FontWeight.normal,
        color: AppColors.textPrimary,
      ));
    return Padding(
      padding: const EdgeInsets.all(8),
      child: numeric ? FittedBox(fit: BoxFit.scaleDown, child: text) : text,
    );
  }
}
