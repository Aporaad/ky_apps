import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../features/auth/presentation/providers/auth_notifier.dart';
import '../../data/models/app_notification_model.dart';
import '../../data/repositories/notification_repository.dart';

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return NotificationRepository(ref.watch(dioClientProvider).dio);
});

/// صندوق الوارد مرتبط بالمستخدم الحالي: يعاد بناؤه عند تغيّر الجلسة، ويُتخلص منه عند إغلاق
/// آخر مستمع، فلا تبقى قائمة مستخدم سابق عالقة في الذاكرة تظهر لمستخدم آخر على نفس الجهاز.
/// التصفية الدفاعية على `targetUserId` حاجز ثانٍ: أي قائمة قديمة أو خاطئة تُحجب قبل الوصول للواجهة.
///
/// The inbox is bound to the current user: it rebuilds when the session changes and disposes
/// when its last listener closes, so a previous user's list can never leak to the next one on
/// a shared device. The defensive `targetUserId` filter is a second barrier against stale data.
final notificationsProvider =
    FutureProvider.autoDispose<List<AppNotificationModel>>((ref) async {
  final currentUserId = ref.watch(
    authNotifierProvider.select((state) => state.user?.id),
  );
  if (currentUserId == null || currentUserId <= 0) {
    return const <AppNotificationModel>[];
  }
  final items = await ref
      .watch(notificationRepositoryProvider)
      .fetchInbox();
  return items
      .where((item) =>
          item.targetUserId == null || item.targetUserId == currentUserId)
      .toList(growable: false);
});
