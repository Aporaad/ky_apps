/// سطر محاولة إرسال — `W_MSG_ATTEMPT_LOG`
/// One delivery attempt — `W_MSG_ATTEMPT_LOG`.
class MessageAttemptModel {
  final int logId;
  final int? attemptNo;
  final String? at;
  final String? stage;
  final String? resultCode;
  final int? httpCode;
  final String? providerMsgId;
  final int? durationMs;
  final String? errorText;

  const MessageAttemptModel({
    required this.logId,
    this.attemptNo,
    this.at,
    this.stage,
    this.resultCode,
    this.httpCode,
    this.providerMsgId,
    this.durationMs,
    this.errorText,
  });

  factory MessageAttemptModel.fromJson(Map<String, dynamic> json) {
    return MessageAttemptModel(
      logId: _int(json['log_id']) ?? 0,
      attemptNo: _int(json['attempt_no']),
      at: _string(json['at']),
      stage: _string(json['stage']),
      resultCode: _string(json['result_code']),
      httpCode: _int(json['http_code']),
      providerMsgId: _string(json['provider_msg_id']),
      durationMs: _int(json['duration_ms']),
      errorText: _string(json['error_text']),
    );
  }

  static int? _int(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    return int.tryParse(v.toString());
  }

  static String? _string(dynamic v) {
    final s = v?.toString().trim();
    return (s == null || s.isEmpty) ? null : s;
  }
}

/// انتقال حالة — `W_MSG_STATUS_HIST`
/// One status transition — `W_MSG_STATUS_HIST`.
class MessageHistoryModel {
  final int histId;
  final String? oldStatus;
  final String? newStatus;
  final String? at;
  final String? module;
  final String? actionName;
  final String? machine;

  const MessageHistoryModel({
    required this.histId,
    this.oldStatus,
    this.newStatus,
    this.at,
    this.module,
    this.actionName,
    this.machine,
  });

  factory MessageHistoryModel.fromJson(Map<String, dynamic> json) {
    return MessageHistoryModel(
      histId: MessageAttemptModel._int(json['hist_id']) ?? 0,
      oldStatus: MessageAttemptModel._string(json['old_status']),
      newStatus: MessageAttemptModel._string(json['new_status']),
      at: MessageAttemptModel._string(json['at']),
      module: MessageAttemptModel._string(json['module']),
      actionName: MessageAttemptModel._string(json['action_name']),
      machine: MessageAttemptModel._string(json['machine']),
    );
  }
}
