import 'dart:convert';
import 'dart:ui' show Color;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'background_handler.dart';

typedef NotificationTapHandler = bool Function(Map<String, dynamic> data);

/// تهيئة FCM والإشعارات المحلية، مع حفظ الضغط المبكر حتى يصبح التنقل جاهزاً.
class NotificationBootstrap {
  NotificationBootstrap._();

  static final FlutterLocalNotificationsPlugin local =
      FlutterLocalNotificationsPlugin();
  static bool firebaseReady = false;
  static NotificationTapHandler? onNotificationTap;
  static VoidCallback? onNotificationReceived;
  static Map<String, dynamic>? _pendingTap;

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'ky_notifications',
    'إشعارات الكبودي',
    description: 'تنبيهات الفواتير والقيود والسندات',
    importance: Importance.high,
  );

  static Future<void> initialize() async {
    if (kIsWeb ||
        !(defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      return;
    }

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );
    await local.initialize(
      settings,
      onDidReceiveNotificationResponse: (response) =>
          _queuePayload(response.payload),
    );
    final android = local.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.createNotificationChannel(_channel);
    final launchDetails = await local.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp ?? false) {
      _queuePayload(launchDetails?.notificationResponse?.payload);
    }

    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseNotificationBackgroundHandler);
      FirebaseMessaging.onMessage.listen(_showForeground);
      FirebaseMessaging.onMessageOpenedApp.listen(_queueRemoteMessage);
      final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
      if (initialMessage != null) _queueRemoteMessage(initialMessage);
      firebaseReady = true;
    } on FirebaseException catch (error) {
      debugPrint('Push notifications unavailable: ${error.code}');
    } catch (error) {
      debugPrint('Push notifications unavailable: $error');
    }
  }

  /// يُستدعى بعد أول إطار؛ إذا لم يكن Navigator جاهزاً فسيبقى الطلب محفوظاً.
  static void dispatchPendingTap() {
    final data = _pendingTap;
    final handler = onNotificationTap;
    if (data == null || handler == null) return;
    if (handler(data)) _pendingTap = null;
  }

  static void _queueRemoteMessage(RemoteMessage message) {
    _queueData(message.data);
  }

  static void _queuePayload(String? payload) {
    if (payload == null || payload.isEmpty) {
      _queueData(const {});
      return;
    }
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map) {
        _queueData(Map<String, dynamic>.from(decoded));
      } else {
        _queueData(const {});
      }
    } catch (_) {
      _queueData(const {});
    }
  }

  static void _queueData(Map<String, dynamic> data) {
    _pendingTap = Map<String, dynamic>.from(data);
    dispatchPendingTap();
  }

  static Future<void> _showForeground(RemoteMessage message) async {
    final title = message.notification?.title ?? message.data['title']?.toString();
    final body = message.notification?.body ?? message.data['body']?.toString();
    if ((title == null || title.isEmpty) && (body == null || body.isEmpty)) return;

    final displayTitle = title ?? 'إشعار جديد';
    final displayBody = body ?? '';
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channel.id,
        _channel.name,
        channelDescription: _channel.description,
        importance: Importance.high,
        priority: Priority.high,
        color: const Color(0xFF7C2D12),
        largeIcon: const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
        subText: 'الكبودي للخياطة الرجالية',
        ticker: displayTitle,
        category: AndroidNotificationCategory.message,
        visibility: NotificationVisibility.public,
        styleInformation: BigTextStyleInformation(
          displayBody,
          contentTitle: displayTitle,
          summaryText: 'الكبودي للخياطة الرجالية',
        ),
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );

    final id = int.tryParse(message.data['notif_id']?.toString() ?? '') ??
        message.messageId?.hashCode ??
        DateTime.now().millisecondsSinceEpoch.remainder(0x7fffffff);
    await local.show(
      id,
      displayTitle,
      displayBody,
      details,
      payload: jsonEncode(message.data),
    );
    onNotificationReceived?.call();
  }
}
