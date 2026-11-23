import '../../../../core/utils/arabic_encoding_utils.dart';

/// نموذج اشتراك مزود — يطابق `ACCOUNTS.PROVIDERS_DTL` كاملاً
/// Provider subscription model — mirrors the whole of `ACCOUNTS.PROVIDERS_DTL`.
///
/// تسمية الحقول السرّية ليست اعتباطية: `GET_API_CONFIG` في أوراكل يقرأ
/// `URL → BASE_URL` و`PASSWORD → SESSION_ID` و`TOKEN → API_KEY`، فالواجهة تسمّيها بأسمائها
/// التشغيلية كي لا يعبث المسؤول بالقيم الخاطئة.
/// The secret field names are not arbitrary: Oracle's GET_API_CONFIG maps URL→BASE_URL,
/// PASSWORD→SESSION_ID and TOKEN→API_KEY, so the UI names them by their operational meaning.
class ProviderSubscriptionModel {
  final int id;
  final int providerId;
  final int? serviceId;
  final int status;
  final String? userName;
  final String? password;
  final String? url;
  final String? body;
  final String? token;
  final int? sendAttemptCnt;
  final int? sentArchive;
  final String? createdAt;
  final String? createdBy;
  final String? updatedAt;
  final String? updatedBy;

  // معلومات الخدمة المرتبطة (تأتي من الخادم بالربط)
  final String? serviceName;
  final String? serviceType;

  /// وجود سرّ/توكن فعلاً (لا قناعاً) — يحدّد ما إذا كان الفحص ممكناً
  /// Whether a secret/token truly exists (not a mask) — decides if a probe is possible.
  final bool hasSession;
  final bool hasToken;

  const ProviderSubscriptionModel({
    required this.id,
    required this.providerId,
    this.serviceId,
    this.status = 1,
    this.userName,
    this.password,
    this.url,
    this.body,
    this.token,
    this.sendAttemptCnt,
    this.sentArchive,
    this.createdAt,
    this.createdBy,
    this.updatedAt,
    this.updatedBy,
    this.serviceName,
    this.serviceType,
    this.hasSession = false,
    this.hasToken = false,
  });

  bool get isEnabled => status == 1;

  /// هل القيمة مقنّعة من الخادم؟ (المستخدم لا يملك صلاحية الكشف)
  /// Is the value masked by the server? (the caller lacks the reveal grant)
  bool get isMasked => password == '***' || token == '***' || userName == '***';

  factory ProviderSubscriptionModel.fromJson(Map<String, dynamic> json) {
    // مفاتيح الخادم فعلية بحروف صغيرة snake_case (`provider_id`)؛ UPPER/camelCase احتياط.
    return ProviderSubscriptionModel(
      id: _parseInt(json['ID'] ?? json['id']) ?? 0,
      providerId: _parseInt(json['PROVIDER_ID'] ?? json['provider_id']) ?? 0,
      serviceId: _parseInt(json['SERVICE_ID'] ?? json['service_id']),
      status: _parseInt(json['STATUS'] ?? json['status']) ?? 1,
      userName: _parseString(json['USER_NAME'] ?? json['user_name'], isArabic: false),
      password: _parseString(json['PASSWORD'] ?? json['password'], isArabic: false),
      url: _parseString(json['URL'] ?? json['url'], isArabic: false),
      body: _parseString(json['BODY'] ?? json['body']),
      token: _parseString(json['TOKEN'] ?? json['token'], isArabic: false),
      sendAttemptCnt: _parseInt(json['SEND_ATTEMPT_CNT'] ?? json['send_attempt_cnt']),
      sentArchive: _parseInt(json['SENT_ARCHIVE'] ?? json['sent_archive']),
      createdAt: _parseString(json['CREATED_AT'] ?? json['created_at'], isArabic: false),
      createdBy: _parseString(json['CREATED_BY'] ?? json['created_by'], isArabic: false),
      updatedAt: _parseString(json['UPDATED_AT'] ?? json['updated_at'], isArabic: false),
      updatedBy: _parseString(json['UPDATED_BY'] ?? json['updated_by'], isArabic: false),
      serviceName: _parseString(json['SERVICE_NAME'] ?? json['service_name']),
      serviceType: _parseString(json['SERVICE_TYPE'] ?? json['service_type'], isArabic: false),
      hasSession: json['has_session'] == true,
      hasToken: json['has_token'] == true,
    );
  }

  ProviderSubscriptionModel copyWith({
    int? status,
    int? serviceId,
    String? userName,
    String? password,
    String? url,
    String? token,
    String? body,
    int? sendAttemptCnt,
    int? sentArchive,
  }) {
    return ProviderSubscriptionModel(
      id: id,
      providerId: providerId,
      serviceId: serviceId ?? this.serviceId,
      status: status ?? this.status,
      userName: userName ?? this.userName,
      password: password ?? this.password,
      url: url ?? this.url,
      token: token ?? this.token,
      body: body ?? this.body,
      sendAttemptCnt: sendAttemptCnt ?? this.sendAttemptCnt,
      sentArchive: sentArchive ?? this.sentArchive,
      createdAt: createdAt,
      createdBy: createdBy,
      updatedAt: updatedAt,
      updatedBy: updatedBy,
      serviceName: serviceName,
      serviceType: serviceType,
      hasSession: hasSession,
      hasToken: hasToken,
    );
  }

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
