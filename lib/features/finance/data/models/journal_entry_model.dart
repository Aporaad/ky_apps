import 'finance_document_key.dart';
import 'finance_parse.dart';

export 'finance_document_key.dart';

class FinanceAudit {
  final String? createdByName;
  final DateTime? createdOn;
  final String? updatedByName;
  final DateTime? updatedOn;
  const FinanceAudit({
    this.createdByName,
    this.createdOn,
    this.updatedByName,
    this.updatedOn,
  });

  factory FinanceAudit.fromJson(Map<String, dynamic> json) => FinanceAudit(
    createdByName: financeText(json, 'created_by_name'),
    createdOn: financeDate(json, 'created_on'),
    updatedByName: financeText(json, 'updated_by_name'),
    updatedOn: financeDate(json, 'updated_on'),
  );
  Map<String, dynamic> toJson() => {
    'created_by_name': createdByName,
    'created_on': createdOn?.toIso8601String(),
    'updated_by_name': updatedByName,
    'updated_on': updatedOn?.toIso8601String(),
  };
}

class EntryTotals {
  final double debit;
  final double credit;
  const EntryTotals({this.debit = 0, this.credit = 0});
  double get difference => (financeCents(debit) - financeCents(credit)) / 100;
  bool get isBalanced =>
      (financeCents(debit) - financeCents(credit)).abs() <= 1;

  factory EntryTotals.fromJson(Map<String, dynamic> json) => EntryTotals(
    debit: financeDouble(json, 'debit') ?? 0,
    credit: financeDouble(json, 'credit') ?? 0,
  );
  factory EntryTotals.fromLines(Iterable<EntryLine> lines) => EntryTotals(
    debit:
        lines.fold<int>(0, (sum, line) => sum + financeCents(line.localDebit)) /
        100,
    credit:
        lines.fold<int>(
          0,
          (sum, line) => sum + financeCents(line.localCredit),
        ) /
        100,
  );
  Map<String, dynamic> toJson() => {
    'debit': debit,
    'credit': credit,
    'difference': difference,
  };
}

/// Debit/credit are in the account currency; local equivalents drive balancing.
class EntryLine {
  final int? seq;
  final int accNo;
  final String accName;
  final int curNo;
  final String curName;
  final double debit;
  final double credit;
  final double price;
  final int? seqPrice;
  final double localDebit;
  final double localCredit;
  final String subDetails;
  final int? custNo;
  final String? custName;
  final int? invoiceNo;

  const EntryLine({
    this.seq,
    required this.accNo,
    this.accName = '',
    this.curNo = 1,
    this.curName = '',
    this.debit = 0,
    this.credit = 0,
    this.price = 1,
    this.seqPrice,
    this.localDebit = 0,
    this.localCredit = 0,
    this.subDetails = '',
    this.custNo,
    this.custName,
    this.invoiceNo,
  });

  factory EntryLine.fromJson(Map<String, dynamic> json) {
    final debit = financeDouble(json, 'debit') ?? 0;
    final credit = financeDouble(json, 'credit') ?? 0;
    final price = financeDouble(json, 'price') ?? 1;
    final accNo = financeInt(json, 'acc_no') ?? 0;
    return EntryLine(
      seq: financeInt(json, 'seq'),
      accNo: accNo,
      accName: financeText(json, 'acc_name') ?? '',
      curNo: financeInt(json, 'cur_no') ?? financeAccountCurrency(accNo),
      curName: financeText(json, 'cur_name') ?? '',
      debit: debit,
      credit: credit,
      price: price,
      seqPrice: financeInt(json, 'seq_price'),
      localDebit:
          financeDouble(json, 'local_debit') ?? financeRound(debit * price),
      localCredit:
          financeDouble(json, 'local_credit') ?? financeRound(credit * price),
      subDetails: financeText(json, 'sub_details') ?? '',
      custNo: financeInt(json, 'cust_no'),
      custName: financeText(json, 'cust_name'),
      invoiceNo: financeInt(json, 'invoice_no'),
    );
  }
  Map<String, dynamic> toJson() => {
    'seq': seq,
    'acc_no': accNo,
    'acc_name': accName,
    'cur_no': curNo,
    'cur_name': curName,
    'debit': debit,
    'credit': credit,
    'price': price,
    'seq_price': seqPrice,
    'local_debit': localDebit,
    'local_credit': localCredit,
    'sub_details': subDetails,
    'cust_no': custNo,
    'cust_name': custName,
    'invoice_no': invoiceNo,
  };
}

class JournalEntrySummary {
  final int entryNo;
  final EntryStatus status;
  final DateTime? date;
  final String details;
  final int? typeNo;
  final String typeName;
  final String sourceName;
  final double total;
  final int linesCount;
  final bool editable;
  final bool periodic;
  final String? readOnlyReason;
  final VoucherLink? voucher;
  final String? createdByName;

  const JournalEntrySummary({
    required this.entryNo,
    required this.status,
    this.date,
    this.details = '',
    this.typeNo,
    this.typeName = '',
    this.sourceName = '',
    this.total = 0,
    this.linesCount = 0,
    this.editable = false,
    this.periodic = false,
    this.readOnlyReason,
    this.voucher,
    this.createdByName,
  });

  EntryKey get key => (status: status, entryNo: entryNo);
  bool get isPosted => status == EntryStatus.posted;
  bool get isClosing => isPosted && typeNo == 100;
  bool get isEditable =>
      editable &&
      voucher == null &&
      (!isPosted || typeNo == 1 || typeNo == 100);
  String get title =>
      isClosing
          ? 'قيد إقفال'
          : isPosted
          ? 'قيد يومية'
          : 'قيد مؤقت';

  factory JournalEntrySummary.fromJson(Map<String, dynamic> json) {
    final link = financeMap(financeField(json, 'voucher'));
    return JournalEntrySummary(
      entryNo: financeInt(json, 'entry_no') ?? 0,
      status:
          financeText(json, 'status', arabic: false) == 'temp'
              ? EntryStatus.temp
              : EntryStatus.posted,
      date: financeDate(json, 'date'),
      details: financeText(json, 'details') ?? '',
      typeNo: financeInt(json, 'type_no'),
      typeName: financeText(json, 'type_name') ?? '',
      sourceName: financeText(json, 'source_name') ?? '',
      total: financeDouble(json, 'total') ?? 0,
      linesCount: financeInt(json, 'lines_count') ?? 0,
      editable: financeBool(json, 'editable'),
      periodic: financeBool(json, 'periodic'),
      readOnlyReason: financeText(json, 'read_only_reason', arabic: false),
      voucher: link.isEmpty ? null : VoucherLink.fromJson(link),
      createdByName: financeText(json, 'created_by_name'),
    );
  }
  Map<String, dynamic> toJson() => {
    'entry_no': entryNo,
    'status': status.name,
    'date': date == null ? null : financeIsoDate(date!),
    'details': details,
    'type_no': typeNo,
    'type_name': typeName,
    'source_name': sourceName,
    'total': total,
    'lines_count': linesCount,
    'editable': editable,
    'periodic': periodic,
    'read_only_reason': readOnlyReason,
    'voucher': voucher?.toJson(),
    'created_by_name': createdByName,
  };
}

class JournalEntryDetail {
  final JournalEntrySummary summary;
  final List<EntryLine> lines;
  final EntryTotals totals;
  final String amountWords;
  final FinanceAudit audit;

  JournalEntryDetail({
    required this.summary,
    required List<EntryLine> lines,
    required this.totals,
    this.amountWords = '',
    this.audit = const FinanceAudit(),
  }) : lines = List.unmodifiable(lines);

  factory JournalEntryDetail.fromJson(Map<String, dynamic> json) {
    final lines =
        financeMaps(
          financeField(json, 'lines'),
        ).map(EntryLine.fromJson).toList();
    final totals = financeMap(financeField(json, 'totals'));
    return JournalEntryDetail(
      summary: JournalEntrySummary.fromJson(json),
      lines: lines,
      totals:
          totals.isEmpty
              ? EntryTotals.fromLines(lines)
              : EntryTotals.fromJson(totals),
      amountWords: financeText(json, 'amount_words') ?? '',
      audit: FinanceAudit.fromJson(financeMap(financeField(json, 'audit'))),
    );
  }
  Map<String, dynamic> toJson() => {
    ...summary.toJson(),
    'lines': lines.map((e) => e.toJson()).toList(),
    'totals': totals.toJson(),
    'amount_words': amountWords,
    'audit': audit.toJson(),
  };
}
