import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/features/notifications/data/models/app_notification_model.dart';

void main() {
  group('AppNotificationModel.fromJson', () {
    test('parses TARGET_USER_ID in upper-case Oracle keys', () {
      final model = AppNotificationModel.fromJson(const {
        'ARCHIVE_ID': 41,
        'TARGET_USER_ID': 103,
        'TITLE': 'title',
        'BODY': 'body',
        'EVENT_TYPE': 'INVOICE_CREATED',
      });
      expect(model.archiveId, 41);
      expect(model.targetUserId, 103);
    });

    test('parses TARGET_USER_ID in lower-case keys', () {
      final model = AppNotificationModel.fromJson(const {
        'archive_id': '7',
        'target_user_id': '1',
        'EVENT_TYPE': 'GENERIC',
      });
      expect(model.archiveId, 7);
      expect(model.targetUserId, 1);
    });

    test('missing target user stays null (generic row)', () {
      final model = AppNotificationModel.fromJson(const {
        'ARCHIVE_ID': 9,
        'EVENT_TYPE': 'GENERIC',
      });
      expect(model.targetUserId, isNull);
    });
  });
}
