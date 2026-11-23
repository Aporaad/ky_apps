import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/cash_box_model.dart';
import 'admin_users_provider.dart';

/// الصناديق النقدية المتاحة لصندوق المستخدم الافتراضي
/// The system's cash boxes available as a user's default treasury.
///
/// `autoDispose` لا نسخة جلسة كاملة: القائمة تُقرأ عند فتح النموذج أو المنتقي ثم تُحرَّر، فأي صندوق
/// يُضاف في النظام يظهر في الفتح التالي بلا إعادة تشغيل، والقائمة قصيرة (عشرة صفوف اليوم) فلا
/// يستحق تخزينها الدائم.
/// autoDispose rather than a session-wide copy: the list is read when the form or picker opens and
/// then released, so a box added later appears on the next open with no restart — and a ten-row
/// list does not deserve permanent caching.
final cashBoxesProvider = FutureProvider.autoDispose<List<CashBoxModel>>((
  ref,
) async {
  final repo = ref.watch(adminUserRepositoryProvider);

  return repo.fetchCashBoxes(cancelToken: CancelToken());
});
