import '../../../../core/utils/arabic_number_words.dart';
import 'finance_parse.dart';
import 'finance_reference_model.dart';
import 'journal_entry_model.dart';
import 'voucher_model.dart';

enum EntryFormMode {
  temp('قيد مؤقت'),
  posted('قيد يومية مرحل'),
  closing('قيد إقفال');

  final String label;
  const EntryFormMode(this.label);
  EntryStatus get status =>
      this == temp ? EntryStatus.temp : EntryStatus.posted;
  String get createCode =>
      this == closing ? 'journal.closing_create' : '${status.module}.create';
}

/// Editable values are immutable; controllers remain confined to the form widgets.
class EntryLineDraft {
  final FinanceAccount? account;
  final double debit;
  final double credit;
  final double price;
  final int? seqPrice;
  final String subDetails;
  final int? custNo;
  final String? custName;
  const EntryLineDraft({
    this.account,
    this.debit = 0,
    this.credit = 0,
    this.price = 1,
    this.seqPrice,
    this.subDetails = '',
    this.custNo,
    this.custName,
  });

  double get localDebit =>
      financeRound(financeRound(debit) * (account?.curNo == 1 ? 1 : price));
  double get localCredit =>
      financeRound(financeRound(credit) * (account?.curNo == 1 ? 1 : price));
  String? get validationError {
    if (account == null || account!.accNo <= 0) return 'اختر الحساب';
    if (!debit.isFinite ||
        !credit.isFinite ||
        debit < 0 ||
        credit < 0 ||
        (financeRound(debit) > 0) == (financeRound(credit) > 0)) {
      return 'أدخل مديناً أو دائناً موجباً فقط';
    }
    if (account!.curNo != 1 &&
        (!price.isFinite || price <= 0 || seqPrice == null)) {
      return 'لا يوجد سعر صرف صالح للعملة';
    }
    if (subDetails.length > 200) return 'البيان الفرعي يتجاوز 200 حرف';
    if (custNo != null && custNo! <= 0) return 'رقم العميل غير صالح';
    return null;
  }

  EntryLineDraft copyWith({
    FinanceAccount? Function()? account,
    double? debit,
    double? credit,
    double? price,
    int? Function()? seqPrice,
    String? subDetails,
    int? Function()? custNo,
    String? Function()? custName,
  }) => EntryLineDraft(
    account: account == null ? this.account : account(),
    debit: debit ?? this.debit,
    credit: credit ?? this.credit,
    price: price ?? this.price,
    seqPrice: seqPrice == null ? this.seqPrice : seqPrice(),
    subDetails: subDetails ?? this.subDetails,
    custNo: custNo == null ? this.custNo : custNo(),
    custName: custName == null ? this.custName : custName(),
  );

  factory EntryLineDraft.fromLine(EntryLine line) => EntryLineDraft(
    account: FinanceAccount(
      accNo: line.accNo,
      accName: line.accName,
      curNo: line.curNo,
      curName: line.curName,
    ),
    debit: line.debit,
    credit: line.credit,
    price: line.price,
    seqPrice: line.seqPrice,
    subDetails: line.subDetails,
    custNo: line.custNo,
    custName: line.custName,
  );

  Map<String, dynamic> toJsonForApi() => {
    'acc_no': account?.accNo,
    'debit': financeRound(debit),
    'credit': financeRound(credit),
    'seq_price': account?.curNo == 1 ? null : seqPrice,
    'sub_details': subDetails.trim(),
    'cust_no': custNo,
  };
}

class EntryFormData {
  final EntryFormMode mode;
  final DateTime date;
  final String details;
  final bool periodic;
  final List<EntryLineDraft> lines;
  EntryFormData({
    required this.mode,
    required this.date,
    required this.details,
    this.periodic = false,
    required List<EntryLineDraft> lines,
  }) : lines = List.unmodifiable(lines);

  EntryTotals get totals => EntryTotals(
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
  int get detailsLimit => mode == EntryFormMode.temp ? 200 : 250;

  String? get validationError {
    if (details.trim().isEmpty) return 'أدخل بيان القيد';
    if (details.length > detailsLimit) {
      return 'بيان القيد يتجاوز $detailsLimit حرفاً';
    }
    if (lines.length < 2 || lines.length > 200) {
      return 'عدد السطور المسموح من 2 إلى 200';
    }
    for (var i = 0; i < lines.length; i++) {
      final error = lines[i].validationError;
      if (error != null) return 'السطر ${i + 1}: $error';
    }
    if (!totals.isBalanced) {
      return 'القيد غير متوازن: الفرق ${financeNumber(totals.difference)}';
    }
    return null;
  }

  factory EntryFormData.fromDetail(JournalEntryDetail detail) => EntryFormData(
    mode:
        !detail.summary.isPosted
            ? EntryFormMode.temp
            : detail.summary.isClosing
            ? EntryFormMode.closing
            : EntryFormMode.posted,
    date: detail.summary.date ?? DateTime.now(),
    details: detail.summary.details,
    periodic: detail.summary.periodic,
    lines: detail.lines.map(EntryLineDraft.fromLine).toList(),
  );

  Map<String, dynamic> toJsonForApi() => {
    'date': financeIsoDate(date),
    'details': details.trim(),
    if (mode == EntryFormMode.temp) 'periodic': periodic,
    if (mode != EntryFormMode.temp)
      'kind': mode == EntryFormMode.closing ? 'closing' : 'journal',
    'lines': lines.map((e) => e.toJsonForApi()).toList(),
  };
}

class VoucherLineDraft {
  final FinanceAccount? account;
  final double amount;
  final String subDetails;
  final int? custNo;
  final String? custName;
  const VoucherLineDraft({
    this.account,
    this.amount = 0,
    this.subDetails = '',
    this.custNo,
    this.custName,
  });

  VoucherLineDraft copyWith({
    FinanceAccount? Function()? account,
    double? amount,
    String? subDetails,
    int? Function()? custNo,
    String? Function()? custName,
  }) => VoucherLineDraft(
    account: account == null ? this.account : account(),
    amount: amount ?? this.amount,
    subDetails: subDetails ?? this.subDetails,
    custNo: custNo == null ? this.custNo : custNo(),
    custName: custName == null ? this.custName : custName(),
  );

  factory VoucherLineDraft.fromLine(VoucherLine line) => VoucherLineDraft(
    account: FinanceAccount(
      accNo: line.accNo,
      accName: line.accName,
      curNo: financeAccountCurrency(line.accNo),
    ),
    amount: line.amount,
    subDetails: line.subDetails,
    custNo: line.custNo,
    custName: line.custName,
  );

  Map<String, dynamic> toJsonForApi() => {
    'acc_no': account?.accNo,
    'amount': financeRound(amount),
    'sub_details': subDetails.trim(),
    'cust_no': custNo,
  };
}

class VoucherFormData {
  final VoucherDirection direction;
  final VoucherSource source;
  final DateTime date;
  final String details;
  final FinanceAccount? box;
  final double price;
  final int? seqPrice;
  final int? manualNo;
  final String telNo;
  final String cheqNo;
  final String bankName;
  final DateTime? cheqDate;
  final int cheqType;
  final String nameInCheq;
  final List<VoucherLineDraft> lines;

  VoucherFormData({
    required this.direction,
    required this.source,
    required this.date,
    required this.details,
    this.box,
    this.price = 1,
    this.seqPrice,
    this.manualNo,
    this.telNo = '',
    this.cheqNo = '',
    this.bankName = '',
    this.cheqDate,
    this.cheqType = 1,
    this.nameInCheq = '',
    required List<VoucherLineDraft> lines,
  }) : lines = List.unmodifiable(lines);

  int get detailsLimit => direction == VoucherDirection.receipt ? 250 : 150;
  double get total =>
      lines.fold<int>(0, (sum, line) => sum + financeCents(line.amount)) / 100;
  String get amountWords => ArabicNumberWords.amount(
    total,
    currency: switch (box?.curNo) {
      2 => 'دولار أمريكي',
      3 => 'ريال سعودي',
      _ => 'ريال يمني',
    },
  );

  String? get validationError {
    if (details.trim().isEmpty) return 'أدخل بيان السند';
    if (details.length > detailsLimit) {
      return 'بيان السند يتجاوز $detailsLimit حرفاً';
    }
    if (box == null || box!.boxKind != source.name) {
      return 'اختر ${source == VoucherSource.cash ? 'الصندوق' : 'البنك'}';
    }
    if (box!.curNo != 1 &&
        (!price.isFinite || price <= 0 || seqPrice == null)) {
      return 'لا يوجد سعر صرف صالح';
    }
    if (lines.isEmpty || lines.length > 199) {
      return 'عدد الحسابات المسموح من 1 إلى 199';
    }
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final account = line.account;
      if (account == null || account.accNo <= 0) {
        return 'اختر حساب السطر ${i + 1}';
      }
      if (account.accNo == box!.accNo) {
        return 'الحساب المقابل يجب أن يختلف عن الصندوق أو البنك';
      }
      if (!line.amount.isFinite || financeRound(line.amount) <= 0) {
        return 'أدخل مبلغاً موجباً للسطر ${i + 1}';
      }
      if (account.curNo != 1 && account.curNo != box!.curNo) {
        return 'عملة الحساب تختلف عن عملة السند';
      }
      if (line.subDetails.length > 200) return 'البيان الفرعي يتجاوز 200 حرف';
      if (line.custNo != null && line.custNo! <= 0) {
        return 'رقم العميل غير صالح';
      }
    }
    if (manualNo != null && manualNo! <= 0) return 'رقم السند اليدوي غير صالح';
    if (telNo.isNotEmpty && !RegExp(r'^\d{1,9}$').hasMatch(telNo)) {
      return 'الهاتف يجب أن يحتوي حتى 9 أرقام';
    }
    if (source == VoucherSource.bank) {
      if (cheqNo.trim().isEmpty || cheqNo.length > 20) {
        return 'أدخل رقم الحوالة أو الشيك (حتى 20 حرفاً)';
      }
      if (bankName.length > 100 || nameInCheq.length > 100) {
        return 'اسم البنك أو المستفيد يتجاوز 100 حرف';
      }
      if (cheqType != 1 && cheqType != 2) return 'نوع الشيك غير صالح';
    }
    return null;
  }

  factory VoucherFormData.fromDetail(VoucherDetail detail) {
    final summary = detail.summary;
    final box = detail.box;
    return VoucherFormData(
      direction: summary.key.direction,
      source: summary.key.source,
      date: summary.date ?? DateTime.now(),
      details: summary.details,
      box:
          box == null
              ? null
              : FinanceAccount(
                accNo: box.accNo,
                accName: box.accName,
                curNo: box.curNo,
                curName: box.curName,
                boxKind: summary.key.source.name,
              ),
      price: detail.curPrice,
      seqPrice: detail.seqPrice,
      manualNo: summary.manualNo,
      telNo: detail.telNo ?? '',
      cheqNo: summary.cheqNo ?? '',
      bankName: summary.bankName ?? '',
      cheqDate: detail.cheqDate,
      cheqType: detail.cheqType ?? 1,
      nameInCheq: detail.nameInCheq ?? '',
      lines: detail.lines.map(VoucherLineDraft.fromLine).toList(),
    );
  }

  Map<String, dynamic> toJsonForApi() => {
    'source': source.name,
    'date': financeIsoDate(date),
    'details': details.trim(),
    'box_acc_no': box?.accNo,
    'seq_price': box?.curNo == 1 ? null : seqPrice,
    if (source == VoucherSource.cash) ...{
      'manual_no': manualNo,
      'tel_no': telNo.isEmpty ? null : telNo,
    },
    if (source == VoucherSource.bank) ...{
      'cheq_no': cheqNo.trim(),
      'bank_name': bankName.trim(),
      'cheq_type': cheqType,
      'cheq_date': financeIsoDate(cheqDate ?? date),
      'name_in_cheq': nameInCheq.trim(),
    },
    'lines': lines.map((e) => e.toJsonForApi()).toList(),
  };
}
