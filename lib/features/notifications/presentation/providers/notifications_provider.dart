import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../features/auth/presentation/providers/auth_notifier.dart';
import '../../data/models/app_notification_model.dart';
import '../../data/repositories/notification_repository.dart';

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return NotificationRepository(ref.watch(dioClientProvider).dio);
});

final notificationsProvider = FutureProvider<List<AppNotificationModel>>((ref) {
  return ref.watch(notificationRepositoryProvider).fetchInbox();
});
