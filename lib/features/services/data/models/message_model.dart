import '../../../../core/utils/arabic_encoding_utils.dart';

/// الحالة المؤثرة للرسالة — مطابقة لحالات الخادم في `MessageStatus`
/// The message's effective status — mirrors the server's `MessageStatus`.
///
/// لا تُشتق من `isSent` وحده: صف الطابور قد يحمل `isSent='F'` (آخر محاولة فشلت) وحالته `pending`
/// (المحرّك سيعيد محاولته). القيمة تأتي جاهزة من الخادم في `status`.
/// Never derived from `isSent` alone: a queue row may carry `isSent='F'` while its real status is
/// `pending` (the engine will retry). The value arrives ready from the server in `status`.
enum MessageStatus {
  pending,
  paused,
  sending,
  unknown,
  failed,
  sent,
  invalid,
  duplicate;

  static MessageStatus parse(dynamic value) {
    final name = value?.toString().toLowerCase() ?? '';
    return MessageStatus.values.firstWhere(
      (s) => s.name == name,
      orElse: () => MessageStatus.unknown,
    );
  }

  String get labelAr => switch (this) {
        MessageStatus.pending => 'منتظرة',
        MessageStatus.paused => 'موقوفة مؤقتاً',
        MessageStatus.sending => 'قيد الإرسال',
        MessageStatus.unknown => 'تحتاج قراراً',
        MessageStatus.failed => 'فاشلة',
        MessageStatus.sent => 'مُرسلة',
        MessageStatus.invalid => 'ليست على واتساب',
        MessageStatus.duplicate => 'مكررة',
      };

  /// هل الصف ما يزال في الطابور؟ (يُعدَّل ويُحذف ويُوقَف)
  /// Is the row still queued? (editable, deletable, pausable)
  bool get isQueued => this == pending || this == paused || this == failed || this == unknown;
}

/// إجراء متاح على رسالة — يأتي محسوباً من الخادم في `actions`
/// An action available on a message — computed by the server in `actions`.
enum MessageAction {
  view,
  edit,
  delete,
  pause,
  resume,
  sendNow,
  resend;

  static MessageAction? parse(dynamic value) {
    final name = value?.toString() ?? '';
    for (final action in MessageAction.values) {
      if (action.name == name) return action;
    }
    return null;
  }

  String get wire => name;

  String get labelAr => switch (this) {
        MessageAction.view => 'استعراض',
        MessageAction.edit => 'تعديل',
        MessageAction.delete => 'حذف',
        MessageAction.pause => 'إيقاف مؤقت',
        MessageAction.resume => 'استئناف',
        MessageAction.sendNow => 'إرسال الآن',
        MessageAction.resend => 'إعادة إرسال',
      };
}

/// نموذج رسالة موحّد لقناتي SMS وواتساب — يطابق صف `MessageQuery` في الخادم
/// Unified message model for SMS & WhatsApp — mirrors the server's `MessageQuery` row.
class MessageModel {
  final int id;
  final String source;
  final MessageStatus status;
  final String? statusLabel;
  final String? queueStatus;
  final String? isSent;
  final String? mobileNo;
  final bool isGroup;
  final int? groupId;
  final String? groupName;
  final String? customerName;
  final String messageText;
  final int? providerId;
  final int? serviceId;
  final String? providerName;
  final String? serviceName;
  final String? serviceType;
  final int? attempts;
  final int? attemptLimit;
  final String? nextAttemptAt;
  final String? lastErrorCode;
  final String? errorMsg;
  final String? requestId;
  final String? providerMsgId;
  final String? sendLock;
  final String? claimedBy;
  final String? claimedAt;
  final String? sendingAt;
  final String? refType;
  final String? refId;
  final String? filePath;
  final String? fileName;
  final String? fileType;
  final String? caption;
  final String? createdAt;
  final String? updatedAt;
  final List<MessageAction> actions;

  const MessageModel({
    required this.id,
    this.source = 'queue',
    this.status = MessageStatus.pending,
    this.statusLabel,
    this.queueStatus,
    this.isSent,
    this.mobileNo,
    this.isGroup = false,
    this.groupId,
    this.groupName,
    this.customerName,
    this.messageText = '',
    this.providerId,
    this.serviceId,
    this.providerName,
    this.serviceName,
    this.serviceType,
    this.attempts,
    this.attemptLimit,
    this.nextAttemptAt,
    this.lastErrorCode,
    this.errorMsg,
    this.requestId,
    this.providerMsgId,
    this.sendLock,
    this.claimedBy,
    this.claimedAt,
    this.sendingAt,
    this.refType,
    this.refId,
    this.filePath,
    this.fileName,
    this.fileType,
    this.caption,
    this.createdAt,
    this.updatedAt,
    this.actions = const [],
  });

  bool get isFromArchive => source == 'archive';

  bool get hasFile =>
      (fileType != null &&
          fileType!.isNotEmpty &&
          !const ['TEXT', 'TXT', 'NONE'].contains(fileType!.toUpperCase())) &&
      filePath != null &&
      filePath!.isNotEmpty;

  bool can(MessageAction action) => actions.contains(action);

  factory MessageModel.fromJson(Map<String, dynamic> json) {
    final rawActions = json['actions'];
    final actions = <MessageAction>[];
    if (rawActions is List) {
      for (final entry in rawActions) {
        final parsed = MessageAction.parse(entry);
        if (parsed != null) actions.add(parsed);
      }
    }

    return MessageModel(
      id: _parseInt(json['id'] ?? json['ID']) ?? 0,
      source: (json['source'] ?? 'queue').toString(),
      status: MessageStatus.parse(json['status']),
      statusLabel: _parseString(json['status_label'], isArabic: false),
      queueStatus: _parseString(json['queue_status'], isArabic: false),
      isSent: _parseString(json['is_sent'], isArabic: false),
      mobileNo: _parseString(json['mobile_no'], isArabic: false),
      isGroup: _parseBool(json['is_group'] ?? json['IS_GROUP']),
      groupId: _parseInt(json['group_id'] ?? json['GROUP_ID']),
      groupName: _parseString(json['group_name'] ?? json['GROUP_NAME']),
      customerName: _parseString(json['customer_name']),
      messageText: _parseString(json['message_text'] ?? json['msg_text']) ?? '',
      providerId: _parseInt(json['provider_id']),
      serviceId: _parseInt(json['service_id']),
      providerName: _parseString(json['provider_name'], isArabic: false),
      serviceName: _parseString(json['service_name']),
      serviceType: _parseString(json['service_type'], isArabic: false),
      attempts: _parseInt(json['attempts']),
      attemptLimit: _parseInt(json['attempt_limit']),
      nextAttemptAt: _parseString(json['next_attempt_at'], isArabic: false),
      lastErrorCode: _parseString(json['last_error_code'], isArabic: false),
      errorMsg: _parseString(json['error_msg'], isArabic: false),
      requestId: _parseString(json['request_id'], isArabic: false),
      providerMsgId: _parseString(json['provider_msg_id'], isArabic: false),
      sendLock: _parseString(json['send_lock'], isArabic: false),
      claimedBy: _parseString(json['claimed_by'], isArabic: false),
      claimedAt: _parseString(json['claimed_at'], isArabic: false),
      sendingAt: _parseString(json['sending_at'], isArabic: false),
      refType: _parseString(json['ref_type'], isArabic: false),
      refId: _parseString(json['ref_id'], isArabic: false),
      filePath: _parseString(json['file_path'], isArabic: false),
      fileName: _parseString(json['file_name']),
      fileType: _parseString(json['file_type'], isArabic: false),
      caption: _parseString(json['caption']),
      createdAt: _parseString(json['created_at'], isArabic: false),
      updatedAt: _parseString(json['updated_at'], isArabic: false),
      actions: actions,
    );
  }

  MessageModel copyWith({
    MessageStatus? status,
    String? messageText,
    String? mobileNo,
    String? customerName,
    int? attempts,
    String? nextAttemptAt,
    String? lastErrorCode,
    String? errorMsg,
    List<MessageAction>? actions,
  }) {
    return MessageModel(
      id: id,
      source: source,
      status: status ?? this.status,
      statusLabel: statusLabel,
      queueStatus: queueStatus,
      isSent: isSent,
      mobileNo: mobileNo ?? this.mobileNo,
      isGroup: isGroup,
      groupId: groupId,
      groupName: groupName,
      customerName: customerName ?? this.customerName,
      messageText: messageText ?? this.messageText,
      providerId: providerId,
      serviceId: serviceId,
      providerName: providerName,
      serviceName: serviceName,
      serviceType: serviceType,
      attempts: attempts ?? this.attempts,
      attemptLimit: attemptLimit,
      nextAttemptAt: nextAttemptAt ?? this.nextAttemptAt,
      lastErrorCode: lastErrorCode ?? this.lastErrorCode,
      errorMsg: errorMsg ?? this.errorMsg,
      requestId: requestId,
      providerMsgId: providerMsgId,
      sendLock: sendLock,
      claimedBy: claimedBy,
      claimedAt: claimedAt,
      sendingAt: sendingAt,
      refType: refType,
      refId: refId,
      filePath: filePath,
      fileName: fileName,
      fileType: fileType,
      caption: caption,
      createdAt: createdAt,
      updatedAt: updatedAt,
      actions: actions ?? this.actions,
    );
  }

  static bool _parseBool(dynamic v) {
    if (v == null) return false;
    if (v is bool) return v;
    if (v is num) return v.toInt() == 1;
    final s = v.toString().trim().toLowerCase();
    return s == '1' || s == 'true' || s == 'yes' || s == 'y';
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
