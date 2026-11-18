import 'finance_document_key.dart';
import 'finance_parse.dart';

enum FinanceSearchField {
  all('الكل'),
  no('الرقم'),
  account('الحساب'),
  customer('العميل'),
  phone('الهاتف'),
  details('البيان'),
  amount('المبلغ');

  final String label;
  const FinanceSearchField(this.label);
}

enum FinanceSearchScope {
  entries('القيود المرحلة'),
  temp('القيود المؤقتة'),
  receipts('سندات القبض'),
  payments('سندات الصرف');

  final String label;
  const FinanceSearchScope(this.label);
  String get viewCode => switch (this) {
    entries => EntryStatus.posted.viewCode,
    temp => EntryStatus.temp.viewCode,
    receipts => VoucherDirection.receipt.viewCode,
    payments => VoucherDirection.payment.viewCode,
  };
}

class FinanceSearchQuery {
  final String query;
  final FinanceSearchField field;
  final DateTime? fromDate;
  final DateTime? toDate;
  final Set<FinanceSearchScope> scopes;
  FinanceSearchQuery({
    required this.query,
    this.field = FinanceSearchField.all,
    this.fromDate,
    this.toDate,
    Set<FinanceSearchScope> scopes = const {},
  }) : scopes = Set.unmodifiable(scopes);

  String? get validationError {
    if (query.trim().isEmpty) return 'أدخل قيمة للبحث';
    if (double.tryParse(query.trim()) == null &&
        (fromDate == null || toDate == null)) {
      return 'حدد بداية ونهاية الفترة للبحث النصي';
    }
    if (fromDate != null && toDate != null && fromDate!.isAfter(toDate!)) {
      return 'بداية الفترة يجب ألا تتجاوز نهايتها';
    }
    return null;
  }

  Map<String, dynamic> toQuery() => {
    'q': query.trim(),
    'field': field.name,
    if (fromDate != null) 'from_date': financeIsoDate(fromDate!),
    if (toDate != null) 'to_date': financeIsoDate(toDate!),
    if (scopes.isNotEmpty) 'scopes[]': scopes.map((e) => e.name).toList(),
  };
}

class FinanceSearchResult {
  final String kind;
  final String? source;
  final int no;
  final int? year;
  final int entryNo;
  final DateTime? date;
  final double amount;
  final String title;
  final String details;
  final int? typeNo;
  final VoucherLink? voucher;
  const FinanceSearchResult({
    required this.kind,
    this.source,
    required this.no,
    this.year,
    this.entryNo = 0,
    this.date,
    this.amount = 0,
    this.title = '',
    this.details = '',
    this.typeNo,
    this.voucher,
  });

  bool get isVoucher => kind == 'receipt' || kind == 'payment';
  EntryKey get entryKey => (
    status: kind == 'temp' ? EntryStatus.temp : EntryStatus.posted,
    entryNo: entryNo > 0 ? entryNo : no,
  );
  VoucherKey? get voucherKey {
    if (!isVoucher || year == null || (source != 'cash' && source != 'bank')) {
      return null;
    }
    return (
      direction: VoucherDirection.parse(kind),
      source: VoucherSource.parse(source),
      no: no,
      year: year!,
    );
  }

  factory FinanceSearchResult.fromJson(Map<String, dynamic> json) {
    final link = financeMap(financeField(json, 'voucher'));
    return FinanceSearchResult(
      kind: financeText(json, 'kind', arabic: false) ?? '',
      source: financeText(json, 'source', arabic: false),
      no: financeInt(json, 'no') ?? 0,
      year: financeInt(json, 'year'),
      entryNo: financeInt(json, 'entry_no') ?? 0,
      date: financeDate(json, 'date'),
      amount: financeDouble(json, 'amount') ?? 0,
      title: financeText(json, 'title') ?? '',
      details: financeText(json, 'details') ?? '',
      typeNo: financeInt(json, 'type_no'),
      voucher: link.isEmpty ? null : VoucherLink.fromJson(link),
    );
  }
  Map<String, dynamic> toJson() => {
    'kind': kind,
    'source': source,
    'no': no,
    'year': year,
    'entry_no': entryNo,
    'date': date == null ? null : financeIsoDate(date!),
    'amount': amount,
    'title': title,
    'details': details,
    'type_no': typeNo,
    'voucher': voucher?.toJson(),
  };
}
