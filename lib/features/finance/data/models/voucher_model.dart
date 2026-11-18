import 'finance_parse.dart';
import 'finance_reference_model.dart';
import 'journal_entry_model.dart';

export 'finance_document_key.dart';

class VoucherSummary {
  final VoucherKey key;
  final DateTime? date;
  final int? accNo;
  final String accName;
  final double amount;
  final int curNo;
  final String curName;
  final String details;
  final int entryNo;
  final int? custNo;
  final int? manualNo;
  final int? billNo;
  final int? invoiceNo;
  final int? boxAccNo;
  final String? bankName;
  final String? cheqNo;
  final int linesCount;
  final bool multi;
  final bool editable;
  final String? readOnlyReason;
  final String? createdByName;

  const VoucherSummary({
    required this.key,
    this.date,
    this.accNo,
    this.accName = '',
    this.amount = 0,
    this.curNo = 1,
    this.curName = '',
    this.details = '',
    this.entryNo = 0,
    this.custNo,
    this.manualNo,
    this.billNo,
    this.invoiceNo,
    this.boxAccNo,
    this.bankName,
    this.cheqNo,
    this.linesCount = 0,
    this.multi = false,
    this.editable = false,
    this.readOnlyReason,
    this.createdByName,
  });

  bool get isMulti => multi || linesCount > 2;
  bool get isLinked => billNo != null || invoiceNo != null;
  bool get isEditable => editable && !isLinked;
  String get title => '${key.direction.label} ${key.source.label}';

  factory VoucherSummary.fromJson(Map<String, dynamic> json) => VoucherSummary(
    key: VoucherLink.fromJson(json).key,
    date: financeDate(json, 'date'),
    accNo: financeInt(json, 'acc_no'),
    accName: financeText(json, 'acc_name') ?? '',
    amount: financeDouble(json, 'amount') ?? 0,
    curNo: financeInt(json, 'cur_no') ?? 1,
    curName: financeText(json, 'cur_name') ?? '',
    details: financeText(json, 'details') ?? '',
    entryNo: financeInt(json, 'entry_no') ?? 0,
    custNo: financeInt(json, 'cust_no'),
    manualNo: financeInt(json, 'manual_no'),
    billNo: financeInt(json, 'bill_no'),
    invoiceNo: financeInt(json, 'invoice_no'),
    boxAccNo: financeInt(json, 'box_acc_no'),
    bankName: financeText(json, 'bank_name'),
    cheqNo: financeText(json, 'cheq_no', arabic: false),
    linesCount: financeInt(json, 'lines_count') ?? 0,
    multi: financeBool(json, 'is_multi'),
    editable: financeBool(json, 'editable'),
    readOnlyReason: financeText(json, 'read_only_reason', arabic: false),
    createdByName: financeText(json, 'created_by_name'),
  );
  Map<String, dynamic> toJson() => {
    ...VoucherLink(key: key, billNo: billNo).toJson(),
    'date': date == null ? null : financeIsoDate(date!),
    'acc_no': accNo,
    'acc_name': accName,
    'amount': amount,
    'cur_no': curNo,
    'cur_name': curName,
    'details': details,
    'entry_no': entryNo,
    'cust_no': custNo,
    'manual_no': manualNo,
    'invoice_no': invoiceNo,
    'box_acc_no': boxAccNo,
    'bank_name': bankName,
    'cheq_no': cheqNo,
    'lines_count': linesCount,
    'is_multi': isMulti,
    'editable': editable,
    'read_only_reason': readOnlyReason,
    'created_by_name': createdByName,
  };
}

/// Counterpart amounts are expressed in the voucher currency, not the account currency.
class VoucherLine {
  final int accNo;
  final String accName;
  final double amount;
  final String subDetails;
  final int? custNo;
  final String? custName;
  const VoucherLine({
    required this.accNo,
    this.accName = '',
    this.amount = 0,
    this.subDetails = '',
    this.custNo,
    this.custName,
  });
  factory VoucherLine.fromJson(Map<String, dynamic> json) => VoucherLine(
    accNo: financeInt(json, 'acc_no') ?? 0,
    accName: financeText(json, 'acc_name') ?? '',
    amount: financeDouble(json, 'amount') ?? 0,
    subDetails: financeText(json, 'sub_details') ?? '',
    custNo: financeInt(json, 'cust_no'),
    custName: financeText(json, 'cust_name'),
  );
  Map<String, dynamic> toJson() => {
    'acc_no': accNo,
    'acc_name': accName,
    'amount': amount,
    'sub_details': subDetails,
    'cust_no': custNo,
    'cust_name': custName,
  };
}

class VoucherDetail {
  final VoucherSummary summary;
  final String amountWords;
  final double curPrice;
  final FinanceAccount? box;
  final List<VoucherLine> lines;
  final List<EntryLine> entryLines;
  final EntryTotals totals;
  final String? telNo;
  final DateTime? cheqDate;
  final int? cheqType;
  final String? nameInCheq;
  final FinanceAudit audit;

  VoucherDetail({
    required this.summary,
    this.amountWords = '',
    this.curPrice = 1,
    this.box,
    List<VoucherLine> lines = const [],
    List<EntryLine> entryLines = const [],
    this.totals = const EntryTotals(),
    this.telNo,
    this.cheqDate,
    this.cheqType,
    this.nameInCheq,
    this.audit = const FinanceAudit(),
  }) : lines = List.unmodifiable(lines),
       entryLines = List.unmodifiable(entryLines);

  /// Existing rates must survive edit; never silently reprice a saved foreign voucher.
  int? get seqPrice {
    for (final line in entryLines) {
      if (line.accNo == box?.accNo) return line.seqPrice;
    }
    return null;
  }

  factory VoucherDetail.fromJson(Map<String, dynamic> json) {
    final entry = financeMap(financeField(json, 'entry'));
    final box = financeMap(financeField(json, 'box'));
    final entryLines =
        financeMaps(
          financeField(entry, 'lines'),
        ).map(EntryLine.fromJson).toList();
    final totals = financeMap(financeField(entry, 'totals'));
    return VoucherDetail(
      summary: VoucherSummary.fromJson(json),
      amountWords: financeText(json, 'amount_words') ?? '',
      curPrice: financeDouble(json, 'cur_price') ?? 1,
      box: box.isEmpty ? null : FinanceAccount.fromJson(box),
      lines:
          financeMaps(
            financeField(json, 'voucher_lines'),
          ).map(VoucherLine.fromJson).toList(),
      entryLines: entryLines,
      totals:
          totals.isEmpty
              ? EntryTotals.fromLines(entryLines)
              : EntryTotals.fromJson(totals),
      telNo: financeText(json, 'tel_no', arabic: false),
      cheqDate: financeDate(json, 'cheq_date'),
      cheqType: financeInt(json, 'cheq_type'),
      nameInCheq: financeText(json, 'name_in_cheq'),
      audit: FinanceAudit.fromJson(financeMap(financeField(json, 'audit'))),
    );
  }

  JournalEntryDetail asEntry() => JournalEntryDetail(
    summary: JournalEntrySummary(
      entryNo: summary.entryNo,
      status: EntryStatus.posted,
      date: summary.date,
      details: summary.details,
      typeName: summary.title,
      total: totals.debit,
      linesCount: entryLines.length,
      voucher: VoucherLink(key: summary.key),
    ),
    lines: entryLines,
    totals: totals,
    audit: audit,
  );

  Map<String, dynamic> toJson() => {
    ...summary.toJson(),
    'amount_words': amountWords,
    'cur_price': curPrice,
    'box': box?.toJson(),
    'voucher_lines': lines.map((e) => e.toJson()).toList(),
    'entry': {
      'entry_no': summary.entryNo,
      'lines': entryLines.map((e) => e.toJson()).toList(),
      'totals': totals.toJson(),
    },
    'tel_no': telNo,
    'cheq_date': cheqDate == null ? null : financeIsoDate(cheqDate!),
    'cheq_type': cheqType,
    'name_in_cheq': nameInCheq,
    'audit': audit.toJson(),
  };
}
