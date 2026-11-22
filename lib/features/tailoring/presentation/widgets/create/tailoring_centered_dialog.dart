import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';

/// نافذة منبثقة موحدة لقسم التفصيل تظهر في **منتصف الشاشة** مع مسافة فارغة أعلى وأسفل
/// تفصلها عن الشاشة الأساسية — كل نوافذ نموذج الإنشاء تستخدمها (طلب المستخدم 2026-11-21).
/// The unified tailoring dialog shown **centred** with empty margins above and below
/// separating it from the base screen — every creation-form window uses it.
///
/// ── العرض يتقيد بأقصى 560px والارتفاع بأقصى 78% من الشاشة مع تمرير داخلي، كي لا تصل
///    النافذة إلى حواف الشاشة مهما كان طول المحتوى.
/// ── The width caps at 560px and the height at 78% of the screen with internal scrolling,
///    so the window never touches the screen edges however long the content grows.
Future<T?> showTailoringCenteredDialog<T>({
  required BuildContext context,
  required String title,
  required WidgetBuilder builder,
  IconData? icon,
  Color? iconColor,
  double maxWidth = 560,
  double maxHeightFactor = 0.78,
  bool barrierDismissible = false,
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierColor: Colors.black45,
    builder: (dialogContext) {
      final size = MediaQuery.sizeOf(dialogContext);

      return Center(
        child: Padding(
          // المسافة الفارغة أعلى وأسفل تفصل النافذة عن الشاشة الأساسية
          // The empty margins above and below separate the window from the base screen.
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 56),
          child: Material(
            color: Colors.white,
            elevation: 12,
            shadowColor: Colors.black26,
            borderRadius: BorderRadius.circular(14),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: maxWidth > size.width * 0.92 ? size.width * 0.92 : maxWidth,
                maxHeight: size.height * maxHeightFactor,
              ),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // شريط العنوان / the title bar
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        border: Border(
                          bottom: BorderSide(color: AppColors.border),
                        ),
                      ),
                      child: Row(
                        children: [
                          if (icon != null) ...[
                            Icon(icon, size: 19, color: iconColor ?? AppColors.accent),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: Text(
                              title,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            tooltip: 'إغلاق',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.close_rounded, size: 19),
                            onPressed: () => Navigator.of(dialogContext).pop(),
                          ),
                        ],
                      ),
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(14),
                        child: builder(dialogContext),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ); // نهاية Center ونهاية جملة الإرجاع / Center + return end
    }, // نهاية builder / builder end
  ); // نهاية showDialog / showDialog end
}

/// صف تسمية-قيمة داخل النوافذ / a label-value row inside the dialogs.
class TailoringDialogRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const TailoringDialogRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.left,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: valueColor ?? AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
