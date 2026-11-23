import '../../../../core/utils/arabic_encoding_utils.dart';

/// نموذج الخدمة — قاموس `ACCOUNTS.SERVICES`
/// Service dictionary model — `ACCOUNTS.SERVICES`.
class ServiceModel {
  final int serviceId;
  final String serviceName;
  final String? serviceType;
  final String? createdAt;

  /// عدد الاشتراكات التي تستخدم هذه الخدمة (يمنع حذفها)
  /// How many subscriptions use this service (blocks deletion).
  final int usageCount;

  const ServiceModel({
    required this.serviceId,
    required this.serviceName,
    this.serviceType,
    this.createdAt,
    this.usageCount = 0,
  });

  /// الأنواع التي يفهمها محرّك الإرسال — قائمة مغلقة في الخادم والعميل
  /// The types the send engine understands — a closed list on both sides.
  static const serviceTypes = ['URL', 'FIREBASE', 'WHATSAPP'];

  bool get isUsed => usageCount > 0;

  factory ServiceModel.fromJson(Map<String, dynamic> json) => ServiceModel(
        serviceId: _parseInt(json['SERVICE_ID'] ?? json['service_id']) ?? 0,
        serviceName: ArabicEncodingUtils.fix(
          json['SERVICE_NAME'] ?? json['service_name'],
        ),
        serviceType: _parseString(json['SERVICE_TYPE'] ?? json['service_type']),
        createdAt: _parseString(json['CREATED_AT'] ?? json['created_at'], isArabic: false),
        usageCount: _parseInt(json['usage_count'] ?? json['USAGE_COUNT']) ?? 0,
      );

  ServiceModel copyWith({String? serviceName, String? serviceType, int? usageCount}) => ServiceModel(
        serviceId: serviceId,
        serviceName: serviceName ?? this.serviceName,
        serviceType: serviceType ?? this.serviceType,
        createdAt: createdAt,
        usageCount: usageCount ?? this.usageCount,
      );

  static int? _parseInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is double) return v.toInt();
    return int.tryParse(v.toString());
  }

  static String? _parseString(dynamic v, {bool isArabic = true}) {
    if (v == null) return null;
    final s = v.toString().trim();
    if (s.isEmpty) return null;
    return isArabic ? ArabicEncodingUtils.fix(s) : s;
  }
}
