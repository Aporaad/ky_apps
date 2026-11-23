import '../../../../core/utils/arabic_encoding_utils.dart';

/// نموذج المزود — يطابق جدول `ACCOUNTS.PROVIDERS`
/// Provider model — mirrors the Oracle ACCOUNTS.PROVIDERS table.
///
/// الاعتبارات (`userName`/`password`) تصل مقنّعة `***` إلا عبر مسار الكشف المستقل؛ النموذج يخزّنها
/// كما جاءت دون افتراض أنها صالحة للكتابة.
/// Credentials arrive masked `***` except on the dedicated reveal route; the model stores them as
/// received without assuming they are write-ready.
class ProviderModel {
  final int providerId;
  final String providerName;
  final int status;
  final String? userName;
  final String? password;
  final String? url;
  final String? type;
  final String? createdAt;
  final String? createdBy;
  final String? updatedAt;
  final String? updatedBy;

  /// عدد الاشتراكات التابعة — يحكم زر الحذف ويوضّح البطاقة
  /// The number of dependent subscriptions — drives the delete guard and the card.
  final int subscriptionsCount;

  /// هل يوجد اعتماد مخزَّن؟ (يُرسله الخادم بلا كشف القيمة)
  /// Is a credential stored? (the server answers without revealing the value)
  final bool credentialsConfigured;

  const ProviderModel({
    required this.providerId,
    required this.providerName,
    this.status = 1,
    this.userName,
    this.password,
    this.url,
    this.type,
    this.createdAt,
    this.createdBy,
    this.updatedAt,
    this.updatedBy,
    this.subscriptionsCount = 0,
    this.credentialsConfigured = false,
  });

  bool get isEnabled => status == 1;

  bool get hasSubscriptions => subscriptionsCount > 0;

  factory ProviderModel.fromJson(Map<String, dynamic> json) {
    // الخادم (yajra-oci8) يُرجع أسماء الأعمدة بحروف صغيرة snake_case (`provider_id`)،
    // تمامًا كما في بقية الموديلات (CustomerModel). نُبقي UPPER كاحتياط.
    return ProviderModel(
      providerId: _parseInt(json['PROVIDER_ID'] ?? json['provider_id']) ?? 0,
      providerName: ArabicEncodingUtils.fix(
        json['PROVIDER_NAME'] ?? json['provider_name'],
      ),
      status: _parseInt(json['STATUS'] ?? json['status']) ?? 1,
      userName: _parseString(json['USER_NAME'] ?? json['user_name'], isArabic: false),
      password: _parseString(json['PASSWORD'] ?? json['password'], isArabic: false),
      url: _parseString(json['URL'] ?? json['url'], isArabic: false),
      type: _parseString(json['TYPE'] ?? json['type']),
      createdAt: _parseString(json['CREATED_AT'] ?? json['created_at'], isArabic: false),
      createdBy: _parseString(json['CREATED_BY'] ?? json['created_by'], isArabic: false),
      updatedAt: _parseString(json['UPDATED_AT'] ?? json['updated_at'], isArabic: false),
      updatedBy: _parseString(json['UPDATED_BY'] ?? json['updated_by'], isArabic: false),
      subscriptionsCount: _parseInt(json['subscriptions_count'] ?? json['SUBSCRIPTIONS_COUNT']) ?? 0,
      credentialsConfigured:
          json['credentials_configured'] == true || json['CREDENTIALS_CONFIGURED'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'PROVIDER_ID': providerId,
        'PROVIDER_NAME': providerName,
        'STATUS': status,
        'USER_NAME': userName,
        'PASSWORD': password,
        'URL': url,
        'TYPE': type,
      };

  ProviderModel copyWith({
    String? providerName,
    int? status,
    String? userName,
    String? password,
    String? url,
    String? type,
    int? subscriptionsCount,
  }) {
    return ProviderModel(
      providerId: providerId,
      providerName: providerName ?? this.providerName,
      status: status ?? this.status,
      userName: userName ?? this.userName,
      password: password ?? this.password,
      url: url ?? this.url,
      type: type ?? this.type,
      createdAt: createdAt,
      createdBy: createdBy,
      updatedAt: updatedAt,
      updatedBy: updatedBy,
      subscriptionsCount: subscriptionsCount ?? this.subscriptionsCount,
      credentialsConfigured: credentialsConfigured,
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
