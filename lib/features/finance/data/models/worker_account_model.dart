import 'finance_parse.dart';

class WorkerAccount {
  final String workerType;
  final int workerId;
  final String workerName;
  final int accNo;
  final String accName;
  final double balance;
  final int curNo;
  final String? curName;

  const WorkerAccount({
    required this.workerType,
    required this.workerId,
    required this.workerName,
    required this.accNo,
    required this.accName,
    required this.balance,
    required this.curNo,
    this.curName,
  });

  factory WorkerAccount.fromJson(Map<String, dynamic> json) => WorkerAccount(
    workerType: financeText(json, 'worker_type', arabic: false) ?? '',
    workerId: financeInt(json, 'worker_id') ?? 0,
    workerName: financeText(json, 'worker_name') ?? '',
    accNo: financeInt(json, 'acc_no') ?? 0,
    accName: financeText(json, 'acc_name') ?? '',
    balance: financeDouble(json, 'balance') ?? 0,
    curNo: financeInt(json, 'cur_no') ?? 1,
    curName: financeText(json, 'cur_name'),
  );

  Map<String, dynamic> toJson() => {
    'worker_type': workerType,
    'worker_id': workerId,
    'worker_name': workerName,
    'acc_no': accNo,
    'acc_name': accName,
    'balance': balance,
    'cur_no': curNo,
    'cur_name': curName,
  };
}
