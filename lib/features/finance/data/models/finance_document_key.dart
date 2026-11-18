import '../../../../core/constants/permission_codes.dart';
import 'finance_parse.dart';

enum EntryStatus {
  posted('entries', 'journal', 'المرحلة', Perm.journalView),
  temp('temp-entries', 'journal_temp', 'المؤقتة', Perm.journalTempView);

  final String path;
  final String module;
  final String label;
  final String viewCode;
  const EntryStatus(this.path, this.module, this.label, this.viewCode);
}

enum VoucherDirection {
  receipt('receipts', 'سند قبض', 'سندات القبض', Perm.receiptsView),
  payment('payments', 'سند صرف', 'سندات الصرف', Perm.paymentsView);

  final String module;
  final String label;
  final String pluralLabel;
  final String viewCode;
  const VoucherDirection(
    this.module,
    this.label,
    this.pluralLabel,
    this.viewCode,
  );

  static VoucherDirection parse(String? value) =>
      value == 'payment' ? payment : receipt;
}

enum VoucherSource {
  cash('نقدي'),
  bank('بنكي');

  final String label;
  const VoucherSource(this.label);
  static VoucherSource parse(String? value) => value == 'bank' ? bank : cash;
}

enum VoucherKind {
  all('الكل'),
  cash('النقدية'),
  bank('البنكية'),
  multi('المتعدد');

  final String label;
  const VoucherKind(this.label);
}

typedef EntryKey = ({EntryStatus status, int entryNo});
typedef VoucherKey =
    ({VoucherDirection direction, VoucherSource source, int no, int year});
typedef VoucherListKey = ({VoucherDirection direction, VoucherKind kind});

/// A voucher's year and source are part of its identity, never optional in navigation.
class VoucherLink {
  final VoucherKey key;
  final int? billNo;
  const VoucherLink({required this.key, this.billNo});

  factory VoucherLink.fromJson(Map<String, dynamic> json) => VoucherLink(
    key: (
      direction: VoucherDirection.parse(
        financeText(json, 'direction', arabic: false),
      ),
      source: VoucherSource.parse(financeText(json, 'source', arabic: false)),
      no: financeInt(json, 'no') ?? 0,
      year: financeInt(json, 'year') ?? 0,
    ),
    billNo: financeInt(json, 'bill_no'),
  );

  Map<String, dynamic> toJson() => {
    'direction': key.direction.name,
    'source': key.source.name,
    'no': key.no,
    'year': key.year,
    'bill_no': billNo,
  };
}
