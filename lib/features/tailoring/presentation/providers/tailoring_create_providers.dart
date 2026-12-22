import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/cutting_bill_filter_options_model.dart';
import '../../data/models/tailoring_create_models.dart';
import '../../data/repositories/tailoring_create_repository.dart';

/// مزودات إنشاء فاتورة التفصيل — المستودع عبر [dioClientProvider] والمرجع كسولة.
/// The cutting-bill creation providers — the repository over [dioClientProvider] and a lazy
/// reference.
///
/// ── حالة النموذج نفسها تعيش محلياً في الشاشة (نفس نمط نموذج المبيعات)، فلا داعي لمسودة
///    Riverpodية: المسودة تُهدم مع الشاشة وتعطّل زر الحفظ يمنع التكرار.
/// ── The form's state lives locally in the screen (the sales-form pattern): no Riverpodian
///    draft — the draft dies with the screen and a disabled save button prevents doubles.

/// مستودع الإنشاء / the creation repository.
final tailoringCreateRepositoryProvider = Provider<TailoringCreateRepository>((
  ref,
) {
  return TailoringCreateRepository(client: ref.watch(dioClientProvider));
});

/// مرجع الإنشاء — يُحمَّل مرة لكل فتح للنموذج ويتجدد عند إعادة الاستدعاء.
/// The creation reference — loaded once per form open, refreshed on invalidate.
final tailoringCreateReferenceProvider =
    FutureProvider.autoDispose<TailoringCreateReference>(
      (ref) async {
        return ref.watch(tailoringCreateRepositoryProvider).fetchReference();
      },
      // بلا إعادة محاولة تلقائية: Riverpod 3 يعيد المحاولة 10 مرات على أي فشل (حتى 401)،
      // فكان الطلب المرفوض يتكرر أثناء نافذة إعادة المصادقة وكل 401 متأخر يعيد فتحها.
      // الإعادة تبقى لزر «إعادة المحاولة» أو لفتح جديد للنموذج.
      // No automatic retry: Riverpod 3 retries any failure 10 times (even a 401), which kept
      // rejected requests firing during the re-auth dialog and each late 401 reopened it.
      // Retry stays on the «إعادة المحاولة» button or a fresh open of the form.
      retry: (_, __) => null,
    );

/// خيارات فلاتر منتقي التعديل من الجداول الأساسية.
/// Edit-picker facets from the base tables.
final tailoringEditFilterOptionsProvider =
    FutureProvider<CuttingBillFilterOptions>((ref) async {
      final token = CancelToken();
      ref.onDispose(token.cancel);

      return ref
          .read(tailoringCreateRepositoryProvider)
          .fetchEditFilters(cancelToken: token);
    });
