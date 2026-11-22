import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';

/// نافذة منبثقة موحدة لقسم التفصيل تظهر في **منتصف الشاشة** مع مسافة فارغة أعلى وأسفل
/// تفصلها عن الشاشة الأساسية — كل نوافذ نموذج الإنشاء تستخدمها.
/// The unified tailoring dialog shown **centred** with empty margins above and below
/// separating it from the base screen — every creation-form window uses it.
///
/// ── يدعم: زر رجوع في شريط العنوان، عناصر إضافية في شريط العنوان (مربع تحديد صغير…)،
///    وشريط سفلي **ثابت** لا يختفي مع التمرير (زر الحفظ/الإضافة).
/// ── Supports: a back button in the title bar, extra title-bar items (a small checkbox…)
///    and a **fixed** bottom bar that never scrolls away (the save/add button).
Future<T?> showTailoringCenteredDialog<T>({
  required BuildContext context,
  required String title,
  required WidgetBuilder builder,
  IconData? icon,
  Color? iconColor,
  double maxWidth = 560,
  double maxHeightFactor = 0.84,

  /// زر الرجوع: يظهر بأيقونة سهم في شريط العنوان ويعود للخطوة السابقة
  /// The back action: a leading arrow in the title bar returning to the previous step.
  VoidCallback? onBack,

  /// عناصر إضافية في شريط العنوان قبل زر الإغلاق (مربع تحديد صغير…)
  /// Extra title-bar items rendered before the close button (a small checkbox…).
  Widget? titleExtra,

  /// شريط سفلي ثابت تحت المحتوى القابل للتمرير — لا يختفي أبداً
  /// A fixed bottom bar under the scrollable content — never scrolls away.
  Widget? bottomBar,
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
          padding: EdgeInsets.symmetric(
            horizontal: size.width < 500 ? 14 : 24,
            vertical: 44,
          ),
          child: Material(
            color: Colors.white,
            elevation: 12,
            shadowColor: Colors.black26,
            borderRadius: BorderRadius.circular(14),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth:
                    maxWidth > size.width * 0.94 ? size.width * 0.94 : maxWidth,
                maxHeight: size.height * maxHeightFactor,
              ),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // شريط العنوان: رجوع (اختياري) + العنوان + إضافات + إغلاق
                    // The title bar: back (optional) + title + extras + close.
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        border: Border(
                          bottom: BorderSide(color: AppColors.border),
                        ),
                      ),
                      child: Row(
                        children: [
                          if (onBack != null)
                            IconButton(
                              tooltip: 'رجوع',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.arrow_back_rounded,
                                  size: 19),
                              onPressed: onBack,
                            ),
                          if (icon != null) ...[
                            Icon(icon,
                                size: 19,
                                color: iconColor ?? AppColors.accent),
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
                            ),
                          ),
                          if (titleExtra != null) titleExtra,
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
                    if (bottomBar != null)
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          border: Border(
                            top: BorderSide(color: AppColors.border),
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        child: bottomBar,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// صف تسمية-قيمة داخل النوافذ — النص كامل يلتف ولا يُخفى أبداً.
/// A label-value row inside the dialogs — the full text wraps and is never hidden.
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
