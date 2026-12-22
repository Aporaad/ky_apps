import '../../../../core/utils/json_value_utils.dart';

/// حساب عهد من جدول `BANK_BOX` الإرثي — خيار في منتقي عهود المستخدم.
/// A custody account from the legacy `BANK_BOX` table — an option in the user's custody picker.
class CustodyAccountModel {
  final int boxNo;
  final String boxName;
  final int? financialAccountNo;

  const CustodyAccountModel({
    required this.boxNo,
    required this.boxName,
    this.financialAccountNo,
  });

  factory CustodyAccountModel.fromJson(Map<String, dynamic> json) {
    return CustodyAccountModel(
      boxNo: JsonValues.asInt(json['box_no'] ?? json['BOX_NO']),
      boxName: JsonValues.arabicOrEmpty(json['box_name'] ?? json['BOX_NAME']),
      financialAccountNo: JsonValues.asIntOrNull(
        json['acc_id'] ?? json['ACC_ID'] ?? json['financial_account_no'],
      ),
    );
  }

  /// الاسم والرقم معاً لأن أسماء العهود قد تتكرر.
  /// Name and number together because custody names may repeat.
  String get label => boxName.isEmpty ? 'حساب $boxNo' : '$boxName ($boxNo)';
}
