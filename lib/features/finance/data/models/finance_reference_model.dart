import 'finance_parse.dart';

class FinanceAccount {
  final int accNo;
  final String accName;
  final int curNo;
  final String curName;
  final String? boxKind;
  final String? boxName;
  final double? balance;
  const FinanceAccount({
    required this.accNo,
    required this.accName,
    this.curNo = 1,
    this.curName = '',
    this.boxKind,
    this.boxName,
    this.balance,
  });

  factory FinanceAccount.fromJson(Map<String, dynamic> json) {
    final no = financeInt(json, 'acc_no') ?? 0;
    return FinanceAccount(
      accNo: no,
      accName: financeText(json, 'acc_name') ?? '',
      curNo: financeInt(json, 'cur_no') ?? financeAccountCurrency(no),
      curName: financeText(json, 'cur_name') ?? '',
      boxKind:
          financeText(json, 'box_kind', arabic: false) ??
          financeText(json, 'kind', arabic: false),
      boxName: financeText(json, 'box_name'),
      balance: financeDouble(json, 'balance'),
    );
  }
  Map<String, dynamic> toJson() => {
    'acc_no': accNo,
    'acc_name': accName,
    'cur_no': curNo,
    'cur_name': curName,
    'box_kind': boxKind,
    'box_name': boxName,
    'balance': balance,
  };
}

class FinanceCustomer {
  final int custNo;
  final String custName;
  final int? accNo;
  final String? tel;
  const FinanceCustomer({
    required this.custNo,
    required this.custName,
    this.accNo,
    this.tel,
  });
  factory FinanceCustomer.fromJson(Map<String, dynamic> json) =>
      FinanceCustomer(
        custNo: financeInt(json, 'cust_no') ?? 0,
        custName: financeText(json, 'cust_name') ?? '',
        accNo: financeInt(json, 'acc_no'),
        tel: financeText(json, 'tel', arabic: false),
      );
  Map<String, dynamic> toJson() => {
    'cust_no': custNo,
    'cust_name': custName,
    'acc_no': accNo,
    'tel': tel,
  };
}

class FinanceCurrency {
  final int curNo;
  final String curName;
  final double price;
  final int? seqPrice;
  const FinanceCurrency({
    required this.curNo,
    required this.curName,
    this.price = 1,
    this.seqPrice,
  });
  bool get hasValidRate => curNo == 1 || (price > 0 && seqPrice != null);
  factory FinanceCurrency.fromJson(Map<String, dynamic> json) =>
      FinanceCurrency(
        curNo: financeInt(json, 'cur_no') ?? 1,
        curName: financeText(json, 'cur_name') ?? '',
        price: financeDouble(json, 'price') ?? 0,
        seqPrice: financeInt(json, 'seq_price'),
      );
  Map<String, dynamic> toJson() => {
    'cur_no': curNo,
    'cur_name': curName,
    'price': price,
    'seq_price': seqPrice,
  };
}

class FinanceEntryType {
  final int no;
  final String name;
  final String source;
  final bool editable;
  const FinanceEntryType({
    required this.no,
    required this.name,
    required this.source,
    this.editable = false,
  });
  factory FinanceEntryType.fromJson(Map<String, dynamic> json) =>
      FinanceEntryType(
        no: financeInt(json, 'no') ?? 0,
        name: financeText(json, 'name') ?? '',
        source: financeText(json, 'source') ?? '',
        editable: financeBool(json, 'editable'),
      );
  Map<String, dynamic> toJson() => {
    'no': no,
    'name': name,
    'source': source,
    'editable': editable,
  };
}

class FinanceChequeType {
  final int value;
  final String label;
  const FinanceChequeType({required this.value, required this.label});
  factory FinanceChequeType.fromJson(Map<String, dynamic> json) =>
      FinanceChequeType(
        value: financeInt(json, 'value') ?? 1,
        label: financeText(json, 'label') ?? '',
      );
  Map<String, dynamic> toJson() => {'value': value, 'label': label};
}

class FinanceReference {
  final List<FinanceEntryType> entryTypes;
  final List<FinanceAccount> boxes;
  final List<FinanceAccount> custodyBoxes;
  final List<FinanceCurrency> currencies;
  final List<FinanceChequeType> chequeTypes;
  final int? defaultCash;
  final int? defaultBank;
  final int maxLines;
  final int localCurrency;
  final DateTime? today;

  FinanceReference({
    List<FinanceEntryType> entryTypes = const [],
    List<FinanceAccount> boxes = const [],
    List<FinanceAccount> custodyBoxes = const [],
    List<FinanceCurrency> currencies = const [],
    List<FinanceChequeType> chequeTypes = const [],
    this.defaultCash,
    this.defaultBank,
    this.maxLines = 200,
    this.localCurrency = 1,
    this.today,
  }) : entryTypes = List.unmodifiable(entryTypes),
       boxes = List.unmodifiable(boxes),
       custodyBoxes = List.unmodifiable(custodyBoxes),
       currencies = List.unmodifiable(currencies),
       chequeTypes = List.unmodifiable(chequeTypes);

  FinanceCurrency? currency(int no) {
    for (final currency in currencies) {
      if (currency.curNo == no) return currency;
    }
    return null;
  }

  List<String> get sources =>
      entryTypes
          .map((e) => e.source)
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList();

  factory FinanceReference.fromJson(Map<String, dynamic> json) {
    final defaults = financeMap(financeField(json, 'default_boxes'));
    return FinanceReference(
      entryTypes:
          financeMaps(
            financeField(json, 'entry_types'),
          ).map(FinanceEntryType.fromJson).toList(),
      boxes:
          financeMaps(
            financeField(json, 'boxes'),
          ).map(FinanceAccount.fromJson).toList(),
      custodyBoxes:
          financeMaps(
            financeField(json, 'custody_boxes'),
          ).map(FinanceAccount.fromJson).toList(),
      currencies:
          financeMaps(
            financeField(json, 'currencies'),
          ).map(FinanceCurrency.fromJson).toList(),
      chequeTypes:
          financeMaps(
            financeField(json, 'cheque_types'),
          ).map(FinanceChequeType.fromJson).toList(),
      defaultCash: financeInt(defaults, 'cash'),
      defaultBank: financeInt(defaults, 'bank'),
      maxLines: financeInt(json, 'max_lines') ?? 200,
      localCurrency: financeInt(json, 'local_currency') ?? 1,
      today: financeDate(json, 'today'),
    );
  }
  Map<String, dynamic> toJson() => {
    'entry_types': entryTypes.map((e) => e.toJson()).toList(),
    'boxes': boxes.map((e) => e.toJson()).toList(),
    'custody_boxes': custodyBoxes.map((e) => e.toJson()).toList(),
    'currencies': currencies.map((e) => e.toJson()).toList(),
    'cheque_types': chequeTypes.map((e) => e.toJson()).toList(),
    'default_boxes': {'cash': defaultCash, 'bank': defaultBank},
    'max_lines': maxLines,
    'local_currency': localCurrency,
    'today': today == null ? null : financeIsoDate(today!),
  };
}
