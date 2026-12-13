import '../../../../core/utils/arabic_encoding_utils.dart';

/// إشعار محفوظ في أرشيف Oracle.
/// A notification stored in the Oracle archive.
class AppNotificationModel {
  const AppNotificationModel({
    required this.archiveId,
    required this.title,
    required this.body,
    required this.eventType,
    this.refType,
    this.refId,
    this.createdOn,
    this.deliveredAt,
  });

  final int archiveId;
  final String title;
  final String body;
  final String eventType;
  final String? refType;
  final int? refId;
  final String? createdOn;
  final String? deliveredAt;

  factory AppNotificationModel.fromJson(Map<String, dynamic> json) {
    String? value(String key) => (json[key] ?? json[key.toLowerCase()])?.toString();
    int? number(String key) => int.tryParse(value(key) ?? '');
    return AppNotificationModel(
      archiveId: number('ARCHIVE_ID') ?? 0,
      title: ArabicEncodingUtils.fix(value('TITLE') ?? 'إشعار جديد'),
      body: ArabicEncodingUtils.fix(value('BODY') ?? ''),
      eventType: value('EVENT_TYPE') ?? 'GENERIC',
      refType: value('REF_TYPE'),
      refId: number('REF_ID'),
      createdOn: value('CREATED_ON'),
      deliveredAt: value('DELIVERED_AT'),
    );
  }
}
