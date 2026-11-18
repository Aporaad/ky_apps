import '../../data/models/finance_parse.dart';
import '../../data/models/journal_entry_model.dart';
import '../../data/models/voucher_model.dart';

class FinanceColumn {
  final String label;
  final double weight;
  final bool numeric;
  const FinanceColumn(this.label, {this.weight = 1, this.numeric = false});
}

/// One column contract for preview, PDF and Excel; numeric amounts retain their type.
class FinanceDocumentTable {
  final List<FinanceColumn> columns;
  final List<List<Object>> rows;
  const FinanceDocumentTable({required this.columns, required this.rows});

  static String text(Object value) => value is double ? financeNumber(value) : value.toString();

  factory FinanceDocumentTable.entry(List<EntryLine> lines, {bool subDetails = true}) {
    final foreign = lines.any((line) => line.curNo != 1);
    return FinanceDocumentTable(
      columns: [
        const FinanceColumn('رقم الحساب', weight: 1.2),
        const FinanceColumn('اسم الحساب', weight: 2),
        const FinanceColumn('العملة'),
        const FinanceColumn('مدين', numeric: true),
        const FinanceColumn('دائن', numeric: true),
        if (foreign) ...[
          const FinanceColumn('سعر الصرف', numeric: true),
          const FinanceColumn('مدين محلي', numeric: true),
          const FinanceColumn('دائن محلي', numeric: true),
        ],
        if (subDetails) const FinanceColumn('البيان الفرعي', weight: 2),
        const FinanceColumn('العميل', weight: 1.3),
      ],
      rows: [for (final line in lines) [
        '${line.accNo}', line.accName, line.curName.isEmpty ? '${line.curNo}' : line.curName,
        line.debit, line.credit,
        if (foreign) ...[line.price, line.localDebit, line.localCredit],
        if (subDetails) line.subDetails,
        [if (line.custNo != null) '${line.custNo}', if (line.custName != null) line.custName!].join(' — '),
      ]],
    );
  }

  factory FinanceDocumentTable.voucher(List<VoucherLine> lines, {bool subDetails = true}) => FinanceDocumentTable(
    columns: [
      const FinanceColumn('رقم الحساب'),
      const FinanceColumn('اسم الحساب', weight: 2),
      const FinanceColumn('المبلغ', numeric: true),
      if (subDetails) const FinanceColumn('البيان الفرعي', weight: 2),
      const FinanceColumn('العميل', weight: 1.3),
    ],
    rows: [for (final line in lines) [
      '${line.accNo}', line.accName, line.amount,
      if (subDetails) line.subDetails,
      [if (line.custNo != null) '${line.custNo}', if (line.custName != null) line.custName!].join(' — '),
    ]],
  );

  factory FinanceDocumentTable.entries(List<JournalEntrySummary> entries) => FinanceDocumentTable(
    columns: const [
      FinanceColumn('رقم القيد'), FinanceColumn('التاريخ'), FinanceColumn('النوع'),
      FinanceColumn('المصدر'), FinanceColumn('البيان', weight: 2),
      FinanceColumn('الإجمالي المحلي', numeric: true), FinanceColumn('المستخدم'),
    ],
    rows: [for (final entry in entries) [
      '${entry.entryNo}', financeDisplayDate(entry.date), entry.typeName.isEmpty ? entry.title : entry.typeName,
      entry.sourceName, entry.details, entry.total, entry.createdByName ?? '',
    ]],
  );

  factory FinanceDocumentTable.vouchers(List<VoucherSummary> vouchers) => FinanceDocumentTable(
    columns: const [
      FinanceColumn('رقم السند/السنة'), FinanceColumn('التاريخ'), FinanceColumn('النوع'),
      FinanceColumn('الحساب', weight: 2), FinanceColumn('العملة'), FinanceColumn('المبلغ', numeric: true),
      FinanceColumn('البيان', weight: 2), FinanceColumn('رقم القيد'),
    ],
    rows: [for (final voucher in vouchers) [
      '${voucher.key.no}/${voucher.key.year}', financeDisplayDate(voucher.date),
      '${voucher.title}${voucher.isMulti ? ' متعدد' : ''}',
      '${voucher.accNo ?? ''} ${voucher.accName}', voucher.curName, voucher.amount,
      voucher.details, '${voucher.entryNo}',
    ]],
  );
}
