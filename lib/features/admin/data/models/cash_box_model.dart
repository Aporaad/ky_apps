import '../../../../core/utils/json_value_utils.dart';

/// صندوق نقدي من شجرة الحسابات — خيار في منتقي «حساب الصندوق الافتراضي»
/// A cash box from the chart of accounts — one option in the default-treasury picker.
///
/// الرقم هو ما يُخزَّن في `APP_USERS.CASH_ACC_NO`، والاسم للعرض فقط: الخادم يقرأ الاثنين من
/// `CHART_ACC` في نطاق الصناديق (121)، فلا نسخة ثانية من أسماء الصناديق في العميل.
/// The number is what `APP_USERS.CASH_ACC_NO` stores; the name is display only. Both come from
/// `CHART_ACC` in the cash-box range (121), so the client keeps no second copy of box names.
class CashBoxModel {
  /// رقم الحساب في `CHART_ACC` (نطاق 121)
  /// The chart account number (121 range).
  final int accNo;

  /// اسم الصندوق بعد إصلاح العربية — قد يصل خاماً من مسار غير مُصلَّح
  /// The box name after the Arabic repair — it may arrive raw from an unrepaired path.
  final String accName;

  const CashBoxModel({required this.accNo, required this.accName});

  factory CashBoxModel.fromJson(Map<String, dynamic> json) {
    return CashBoxModel(
      accNo: JsonValues.asInt(json['acc_no'] ?? json['ACC_NO']),
      accName: JsonValues.arabicOrEmpty(json['acc_name'] ?? json['ACC_NAME']),
    );
  }

  /// «اسم الصندوق (رقمه)» — الصيغة الموحّدة للعرض في الحقل وفي قائمة الاختيار
  /// "Box name (its number)" — the one display form used by the field and the list.
  ///
  /// الرقم لا يُخفى: كثير من الصناديق تتشارك الاسم (صندوق رئيسي ريال/دولار)، والرقم وحده يفصلها.
  /// The number is never hidden: several boxes share a name across currencies, and only the
  /// number tells them apart.
  String get label => accName.isEmpty ? 'حساب $accNo' : '$accName ($accNo)';
}
