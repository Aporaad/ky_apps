import 'dart:ui';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// معالج أعلى المستوى يعمل في isolate مستقل عند وصول رسالة بيانات في الخلفية.
/// Top-level background callback invoked in its own isolate for background messages.
@pragma('vm:entry-point')
Future<void> firebaseNotificationBackgroundHandler(
  RemoteMessage message,
) async {
  if (Firebase.apps.isEmpty) await Firebase.initializeApp();
  // FCM notification payload is rendered by Android/iOS while the app is in background.
  // Showing it again through the local plugin creates the observed duplicate notification.
  if (message.notification != null) return;

  final title =
      message.notification?.title ?? message.data['title']?.toString();
  final body = message.notification?.body ?? message.data['body']?.toString();
  if (title == null && body == null) return;
  final plugin = FlutterLocalNotificationsPlugin();
  const settings = InitializationSettings(
    android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    iOS: DarwinInitializationSettings(),
  );
  await plugin.initialize(settings);
  final displayTitle = title ?? 'إشعار جديد';
  final displayBody = body ?? '';
  await plugin.show(
    message.messageId.hashCode,
    displayTitle,
    displayBody,
    NotificationDetails(
      android: AndroidNotificationDetails(
        'ky_notifications',
        'إشعارات التطبيق',
        channelDescription: 'تنبيهات أحداث نظام الديرمان',
        importance: Importance.high,
        priority: Priority.high,
        color: const Color(0xFF7C2D12),
        largeIcon: const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
        ticker: displayTitle,
        visibility: NotificationVisibility.public,
        styleInformation: BigTextStyleInformation(
          displayBody,
          contentTitle: displayTitle,
        ),
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    ),
  );
}
