import '../../../../core/utils/arabic_encoding_utils.dart';

/// نموذج إشعار إداري (من الطابور أو الأرشيف)
class ServiceNotificationModel {
  const ServiceNotificationModel({
    required this.source,
    required this.notifId,
    this.archiveId,
    this.targetUserId,
    this.targetUserName = '',
    this.targetAccNo,
    required this.title,
    required this.body,
    required this.eventType,
    this.refType,
    this.refId,
    required this.status,
    this.attempts = 0,
    this.lastError,
    this.createdOn,
    this.pushedAt,
    this.sentAt,
    this.fcmMsgId,
    this.deliveredAt,
    this.recipientCount = 0,
  });

  final String source; // 'queue' | 'archive'
  final int notifId;
  final int? archiveId;
  final int? targetUserId;
  final String targetUserName;
  final String? targetAccNo;
  final String title;
  final String body;
  final String eventType;
  final String? refType;
  final int? refId;
  final String status; // NEW, PAUSED, PUSHED, SENT, FAILED
  final int attempts;
  final String? lastError;
  final String? createdOn;
  final String? pushedAt;
  final String? sentAt;
  final String? fcmMsgId;
  final String? deliveredAt;
  final int recipientCount;

  bool get isQueue => source == 'queue';
  bool get isPending => status == 'NEW' || status == 'PAUSED';
  bool get isPaused => status == 'PAUSED';
  bool get isFailed => status == 'FAILED';
  bool get isSent => status == 'SENT' || status == 'PUSHED';

  factory ServiceNotificationModel.fromJson(Map<String, dynamic> json) {
    return ServiceNotificationModel(
      source: _parseString(json['source'] ?? json['SOURCE'], isArabic: false),
      notifId: _parseInt(json['notif_id'] ?? json['NOTIF_ID']) ?? 0,
      archiveId: _parseInt(json['archive_id'] ?? json['ARCHIVE_ID']),
      targetUserId: _parseInt(
        json['target_user_id'] ?? json['TARGET_USER_ID'],
      ),
      targetUserName: _parseString(
        json['target_user_name'] ?? json['TARGET_USER_NAME'],
      ),
      targetAccNo: _parseNullableString(
        json['target_acc_no'] ?? json['TARGET_ACC_NO'],
        isArabic: false,
      ),
      title: _parseString(json['title'] ?? json['TITLE']),
      body: _parseString(json['body'] ?? json['BODY']),
      eventType: _parseString(
        json['event_type'] ?? json['EVENT_TYPE'] ?? 'GENERIC',
        isArabic: false,
      ),
      refType: _parseNullableString(
        json['ref_type'] ?? json['REF_TYPE'],
        isArabic: false,
      ),
      refId: _parseInt(json['ref_id'] ?? json['REF_ID']),
      status: _parseString(
        json['status'] ?? json['STATUS'] ?? 'NEW',
        isArabic: false,
      ),
      attempts: _parseInt(json['attempts'] ?? json['ATTEMPTS']) ?? 0,
      lastError: _parseNullableString(
        json['last_error'] ?? json['LAST_ERROR'],
      ),
      createdOn: _parseNullableString(
        json['created_on'] ?? json['CREATED_ON'],
        isArabic: false,
      ),
      pushedAt: _parseNullableString(
        json['pushed_at'] ?? json['PUSHED_AT'],
        isArabic: false,
      ),
      sentAt: _parseNullableString(
        json['sent_at'] ?? json['SENT_AT'],
        isArabic: false,
      ),
      fcmMsgId: _parseNullableString(
        json['fcm_msg_id'] ?? json['FCM_MSG_ID'],
        isArabic: false,
      ),
      deliveredAt: _parseNullableString(
        json['delivered_at'] ?? json['DELIVERED_AT'],
        isArabic: false,
      ),
      recipientCount:
          _parseInt(json['recipient_count'] ?? json['RECIPIENT_COUNT']) ?? 0,
    );
  }

  static int? _parseInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString());
  }

  static String _parseString(dynamic v, {bool isArabic = true}) {
    if (v == null) return '';
    final s = v.toString();
    return isArabic ? ArabicEncodingUtils.fix(s) : s;
  }

  static String? _parseNullableString(dynamic v, {bool isArabic = true}) {
    if (v == null) return null;
    final s = v.toString().trim();
    if (s.isEmpty) return null;
    return isArabic ? ArabicEncodingUtils.fix(s) : s;
  }
}
