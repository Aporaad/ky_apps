import 'purchase_parse.dart';

/// مورد في القائمة أو البطاقة — رصيده بعملة حسابه
/// A supplier row — its balance is in its own account currency.
class SupplierModel {
  const SupplierModel({
    required this.provNo,
    required this.name,
    required this.accNo,
    required this.curNo,
    required this.address,
    required this.phone1,
    required this.phone2,
    required this.postbox,
    required this.email,
    required this.fax,
    required this.balance,
    required this.balanceType,
    required this.billCount,
    required this.billNet,
    required this.returnCount,
    required this.lastBuy,
    required this.sharedCount,
    required this.stats,
    required this.recentDocuments,
  });

  factory SupplierModel.fromJson(Map<String, dynamic> json) {
    return SupplierModel(
      provNo: purchaseInt(json, 'prov_no') ?? 0,
      name: purchaseText(json, 'name') ?? '—',
      accNo: purchaseInt(json, 'acc_no'),
      curNo: purchaseInt(json, 'cur_no') ?? 1,
      address: purchaseText(json, 'address'),
      phone1: purchasePlainText(json, 'phone1'),
      phone2: purchasePlainText(json, 'phone2'),
      postbox: purchasePlainText(json, 'postbox'),
      email: purchasePlainText(json, 'email'),
      fax: purchasePlainText(json, 'fax'),
      balance: purchaseDouble(json, 'balance') ?? 0,
      balanceType: purchasePlainText(json, 'balance_type') ?? 'zero',
      billCount: purchaseInt(json, 'bill_count') ?? 0,
      billNet: purchaseDouble(json, 'bill_net') ?? 0,
      returnCount: purchaseInt(json, 'return_count') ?? 0,
      lastBuy: purchaseDate(json, 'last_buy'),
      sharedCount: purchaseInt(json, 'shared_count') ?? 1,
      stats: purchaseField(json, 'stats') is Map
          ? SupplierStats.fromJson(
              (purchaseField(json, 'stats') as Map).cast<String, dynamic>())
          : null,
      recentDocuments: purchaseList(purchaseField(json, 'recent_documents'))
          .map(SupplierDocument.fromJson)
          .toList(),
    );
  }

  final int provNo;
  final String name;
  final int? accNo;
  final int curNo;
  final String? address;
  final String? phone1;
  final String? phone2;
  final String? postbox;
  final String? email;
  final String? fax;
  final double balance;
  final String balanceType;
  final int billCount;
  final double billNet;
  final int returnCount;
  final DateTime? lastBuy;
  final int sharedCount;
  final SupplierStats? stats;
  final List<SupplierDocument> recentDocuments;

  bool get isShared => sharedCount > 1;

  /// الرصيد كما يعرضه المحاسب: الدائن (له) موجب
  /// The balance as an accountant reads it: credit (owed to the supplier) is positive.
  double get displayBalance => -balance;

  String get balanceLabel =>
      balanceType == 'zero' ? 'مُسدَّد' : (balance < 0 ? 'دائن' : 'مدين');
}

/// إحصاءات المورد في بطاقته
/// A supplier's counters on its card.
class SupplierStats {
  const SupplierStats({
    required this.billCount,
    required this.billNet,
    required this.billNetBase,
    required this.returnCount,
    required this.returnNet,
    required this.balance,
    required this.lastBuy,
    required this.sharedCount,
  });

  factory SupplierStats.fromJson(Map<String, dynamic> json) {
    return SupplierStats(
      billCount: purchaseInt(json, 'bill_count') ?? 0,
      billNet: purchaseDouble(json, 'bill_net') ?? 0,
      billNetBase: purchaseDouble(json, 'bill_net_base') ?? 0,
      returnCount: purchaseInt(json, 'return_count') ?? 0,
      returnNet: purchaseDouble(json, 'return_net') ?? 0,
      balance: purchaseDouble(json, 'balance') ?? 0,
      lastBuy: purchaseDate(json, 'last_buy'),
      sharedCount: purchaseInt(json, 'shared_count') ?? 1,
    );
  }

  final int billCount;
  final double billNet;
  final double billNetBase;
  final int returnCount;
  final double returnNet;
  final double balance;
  final DateTime? lastBuy;
  final int sharedCount;
}

/// مستند حديث في بطاقة المورد
/// A recent document inside the supplier card.
class SupplierDocument {
  const SupplierDocument({
    required this.billNo,
    required this.year,
    required this.billType,
    required this.date,
    required this.net,
    required this.curNo,
    required this.curPrice,
    required this.details,
  });

  factory SupplierDocument.fromJson(Map<String, dynamic> json) {
    return SupplierDocument(
      billNo: purchaseInt(json, 'bill_no') ?? 0,
      year: purchaseInt(json, 'year') ?? 0,
      billType: purchaseInt(json, 'bill_type') ?? 1,
      date: purchaseDate(json, 'date'),
      net: purchaseDouble(json, 'net') ?? 0,
      curNo: purchaseInt(json, 'cur_no') ?? 1,
      curPrice: purchaseDouble(json, 'cur_price') ?? 1,
      details: purchaseText(json, 'details'),
    );
  }

  final int billNo;
  final int year;
  final int billType;
  final DateTime? date;
  final double net;
  final int curNo;
  final double curPrice;
  final String? details;

  double get netBase => net * curPrice;
}

/// خيار مورد في منتَقي النماذج
/// A supplier option for form pickers.
class SupplierOption {
  const SupplierOption({
    required this.provNo,
    required this.name,
    required this.accNo,
    required this.curNo,
    required this.balance,
  });

  factory SupplierOption.fromJson(Map<String, dynamic> json) {
    return SupplierOption(
      provNo: purchaseInt(json, 'prov_no') ?? 0,
      name: purchaseText(json, 'name') ?? '—',
      accNo: purchaseInt(json, 'acc_no'),
      curNo: purchaseInt(json, 'cur_no') ?? 1,
      balance: purchaseDouble(json, 'balance') ?? 0,
    );
  }

  final int provNo;
  final String name;
  final int? accNo;
  final int curNo;
  final double balance;
}

/// سطر كشف حساب المورد
/// A supplier statement row.
class SupplierStatementRow {
  const SupplierStatementRow({
    required this.entryNo,
    required this.date,
    required this.typeName,
    required this.details,
    required this.debit,
    required this.credit,
    required this.balance,
  });

  factory SupplierStatementRow.fromJson(Map<String, dynamic> json) {
    return SupplierStatementRow(
      entryNo: purchaseInt(json, 'entry_no'),
      date: purchasePlainText(json, 'date'),
      typeName: purchaseText(json, 'type_name'),
      details: purchaseText(json, 'details'),
      debit: purchaseDouble(json, 'debit') ?? 0,
      credit: purchaseDouble(json, 'credit') ?? 0,
      balance: purchaseDouble(json, 'balance') ?? 0,
    );
  }

  final int? entryNo;
  final String? date;
  final String? typeName;
  final String? details;
  final double debit;
  final double credit;
  final double balance;
}

/// كشف حساب المورد كاملاً
/// A supplier's full statement.
class SupplierStatement {
  const SupplierStatement({
    required this.supplier,
    required this.accNo,
    required this.curNo,
    required this.sharedAccount,
    required this.openingBalance,
    required this.totalDebit,
    required this.totalCredit,
    required this.closingBalance,
    required this.rows,
  });

  factory SupplierStatement.fromJson(Map<String, dynamic> json) {
    final supplier = purchaseField(json, 'supplier');

    return SupplierStatement(
      supplier: supplier is Map
          ? SupplierModel.fromJson(supplier.cast<String, dynamic>())
          : null,
      accNo: purchaseInt(json, 'acc_no'),
      curNo: purchaseInt(json, 'cur_no') ?? 1,
      sharedAccount: purchaseField(json, 'shared_account') == true,
      openingBalance: purchaseDouble(json, 'opening_balance') ?? 0,
      totalDebit: purchaseDouble(json, 'total_debit') ?? 0,
      totalCredit: purchaseDouble(json, 'total_credit') ?? 0,
      closingBalance: purchaseDouble(json, 'closing_balance') ?? 0,
      rows: purchaseList(purchaseField(json, 'rows'))
          .map(SupplierStatementRow.fromJson)
          .toList(),
    );
  }

  final SupplierModel? supplier;
  final int? accNo;
  final int curNo;
  final bool sharedAccount;
  final double openingBalance;
  final double totalDebit;
  final double totalCredit;
  final double closingBalance;
  final List<SupplierStatementRow> rows;
}
