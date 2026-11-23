import '../../data/models/finance_parse.dart';
import '../../data/models/journal_entry_model.dart';
import '../../data/models/voucher_model.dart';

/// عمود واحد في جدول المستند.
/// One document-table column.
///
/// ── `width` عرض التصميم بالبكسل المنطقي لا نسبة: العمود يجب أن يبقى عريضاً بما يكفي
///    لرأس عموده ولقيمه، والجدول كلّه هو ما يتقلّص مع الشاشة لا العمود وحده.
/// ── `width` is a design width in logical pixels, not a share: a column must stay wide enough
///    for its own caption and values, and the whole table is what shrinks with the screen —
///    never the column alone.
class FinanceColumn {
  final String label;
  final double width;
  final bool numeric;
  const FinanceColumn(this.label, {this.width = 90, this.numeric = false});
}

/// عقد الأعمدة الواحد للاستعراض وPDF وExcel؛ الأرقام تبقى أرقاماً.
/// One column contract for preview, PDF and Excel; numeric amounts retain their type.
class FinanceDocumentTable {
  final List<FinanceColumn> columns;
  final List<List<Object>> rows;
  const FinanceDocumentTable({required this.columns, required this.rows});

  static String text(Object value) =>
      value is double ? financeNumber(value) : value.toString();

  factory FinanceDocumentTable.entry(
    List<EntryLine> lines, {
    bool subDetails = true,
  }) {
    final foreign = lines.any((line) => line.curNo != 1);

    return FinanceDocumentTable(
      columns: [
        const FinanceColumn('رقم الحساب', width: 64),
        const FinanceColumn('اسم الحساب', width: 132),
        const FinanceColumn('العملة', width: 50),
        const FinanceColumn('مدين', width: 70, numeric: true),
        const FinanceColumn('دائن', width: 70, numeric: true),
        if (foreign) ...[
          const FinanceColumn('سعر الصرف', width: 52, numeric: true),
          const FinanceColumn('مدين محلي', width: 70, numeric: true),
          const FinanceColumn('دائن محلي', width: 70, numeric: true),
        ],
        if (subDetails) const FinanceColumn('البيان الفرعي', width: 104),
        const FinanceColumn('العميل', width: 74),
      ],
      rows: [
        for (final line in lines)
          [
            '${line.accNo}',
            line.accName,
            line.curName.isEmpty ? '${line.curNo}' : line.curName,
            line.debit,
            line.credit,
            if (foreign) ...[line.price, line.localDebit, line.localCredit],
            if (subDetails) line.subDetails,
            [
              if (line.custNo != null) '${line.custNo}',
              if (line.custName != null) line.custName!,
            ].join(' — '),
          ],
      ],
    );
  }

  factory FinanceDocumentTable.voucher(
    List<VoucherLine> lines, {
    bool subDetails = true,
  }) => FinanceDocumentTable(
    columns: [
      const FinanceColumn('رقم الحساب', width: 64),
      const FinanceColumn('اسم الحساب', width: 132),
      const FinanceColumn('المبلغ', width: 80, numeric: true),
      if (subDetails) const FinanceColumn('البيان الفرعي', width: 104),
      const FinanceColumn('العميل', width: 74),
    ],
    rows: [
      for (final line in lines)
        [
          '${line.accNo}',
          line.accName,
          line.amount,
          if (subDetails) line.subDetails,
          [
            if (line.custNo != null) '${line.custNo}',
            if (line.custName != null) line.custName!,
          ].join(' — '),
        ],
    ],
  );

  /// مجموع عروض التصميم — عرض الجدول الذي يُقاس عليه التصغير
  /// The sum of the design widths — the table's own width before it is scaled to the screen.
  double get designWidth =>
      columns.fold<double>(0, (sum, column) => sum + column.width);
}
