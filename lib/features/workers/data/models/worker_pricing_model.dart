import '../../../../core/utils/arabic_encoding_utils.dart';
import 'worker_model.dart';

/// نموذج تسعيرة قصاص أو خياط من جداول Oracle القديمة.
/// Pricing row for a cutter or tailor from the legacy Oracle tables.
class WorkerPricingModel {
  final int seq;
  final int workerNo;
  final int requestType;
  final int styleNo;
  final String styleName;
  final double piecePrice;
  final double? addCost1;
  final double? addCost2;
  final double? addCost3;
  final String? notes;

  const WorkerPricingModel({
    required this.seq,
    required this.workerNo,
    required this.requestType,
    required this.styleNo,
    required this.styleName,
    required this.piecePrice,
    this.addCost1,
    this.addCost2,
    this.addCost3,
    this.notes,
  });

  factory WorkerPricingModel.fromJson(Map<String, dynamic> json) {
    return WorkerPricingModel(
      seq: _parseInt(json['SEQ'] ?? json['seq']) ?? 0,
      workerNo: _parseInt(json['CUTTER_NO'] ?? json['cutter_no'] ?? json['TAILOR_NO'] ?? json['tailor_no'] ?? json['worker_no']) ?? 0,
      requestType: _parseInt(json['CUST_GROUP_ID'] ?? json['cust_group_id']) ?? 0,
      styleNo: _parseInt(json['STYLE_NO'] ?? json['style_no']) ?? 0,
      styleName: ArabicEncodingUtils.fix(json['STYLE_NAME'] ?? json['style_name']),
      piecePrice: _parseDouble(json['PIECE_PRICE'] ?? json['piece_price']) ?? 0,
      addCost1: _parseDouble(json['ADD_COST1'] ?? json['add_cost1']),
      addCost2: _parseDouble(json['ADD_COST2'] ?? json['add_cost2']),
      addCost3: _parseDouble(json['ADD_COST3'] ?? json['add_cost3']),
      notes: _parseArabic(json['NOTES1'] ?? json['notes1']),
    );
  }

  /// بيانات التسعيرة للكتابة؛ لا تُرسل أجور الإضافات للقصاص مطلقاً.
  /// Pricing payload; additional wages are never sent for cutters.
  Map<String, dynamic> toJsonForApi(WorkerType type) => {
        'cust_group_id': requestType,
        'style_no': styleNo,
        'piece_price': piecePrice,
        'notes1': notes,
        if (type == WorkerType.tailor) ...{
          'add_cost1': addCost1 ?? 0,
          'add_cost2': addCost2 ?? 0,
          'add_cost3': addCost3 ?? 0,
        },
      };

  WorkerPricingModel copyWith({
    int? seq,
    int? workerNo,
    int? requestType,
    int? styleNo,
    String? styleName,
    double? piecePrice,
    double? addCost1,
    double? addCost2,
    double? addCost3,
    String? notes,
  }) => WorkerPricingModel(
        seq: seq ?? this.seq,
        workerNo: workerNo ?? this.workerNo,
        requestType: requestType ?? this.requestType,
        styleNo: styleNo ?? this.styleNo,
        styleName: styleName ?? this.styleName,
        piecePrice: piecePrice ?? this.piecePrice,
        addCost1: addCost1 ?? this.addCost1,
        addCost2: addCost2 ?? this.addCost2,
        addCost3: addCost3 ?? this.addCost3,
        notes: notes ?? this.notes,
      );

  static int? _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return value == null ? null : int.tryParse(value.toString());
  }

  static double? _parseDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return value == null ? null : double.tryParse(value.toString());
  }

  static String _parseArabic(dynamic value) {
    if (value == null) return '';
    final text = value.toString().trim();
    return text.isEmpty ? '' : ArabicEncodingUtils.fix(text);
  }
}
