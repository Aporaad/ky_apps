import 'dart:async';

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
      final media = MediaQuery.of(dialogContext);
      final size = media.size;
      // الفتحة السفلية للكيبورد — النافذة تُرفع فوقه فلا يُغطى أي حقل
      // The keyboard's bottom inset — the window rises above it so no field is hidden.
      final bottomInset = media.viewInsets.bottom;
      final available = size.height - bottomInset;
      final verticalPad = available < 460 ? 14.0 : 44.0;

      // بعد فتح الكيبورد: مرّر الحقل المركّز إلى الظهور داخل النافذة
      // After the keyboard opens: scroll the focused field into view inside the window.
      if (bottomInset > 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final focusContext = FocusManager.instance.primaryFocus?.context;

          if (focusContext != null && focusContext.mounted) {
            Scrollable.ensureVisible(
              focusContext,
              duration: const Duration(milliseconds: 160),
              alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
            );
          }
        });
      }

      return AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Center(
          child: Padding(
            // المسافة الفارغة أعلى وأسفل تفصل النافذة عن الشاشة الأساسية
            // The empty margins above and below separate the window from the base screen.
            padding: EdgeInsets.symmetric(
              horizontal: size.width < 500 ? 14 : 24,
              vertical: verticalPad,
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
                      maxWidth > size.width * 0.94
                          ? size.width * 0.94
                          : maxWidth,
                  // أقصى ارتفاع = المتاح فوق الكيبورد، وبلا تجاوز نسبة الشاشة
                  // Max height = what is available above the keyboard, capped by the screen ratio.
                  maxHeight: () {
                    final computed = available - verticalPad * 2;
                    final hardMax = size.height * maxHeightFactor;
                    final chosen = computed < hardMax ? computed : hardMax;

                    return chosen < 80 ? 80.0 : chosen;
                  }(),
                ),
                // نص النافذة لا يتضخم بنمط الخط الكبير — يبقى بسطر واحد في مكانه
                // The window text never inflates with the large-font mode — it stays
                // on one line in place.
                child: MediaQuery.withClampedTextScaling(
                  minScaleFactor: 0.85,
                  maxScaleFactor: 1.0,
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
                                  icon: const Icon(
                                    Icons.arrow_back_rounded,
                                    size: 19,
                                  ),
                                  onPressed: onBack,
                                ),
                              if (icon != null) ...[
                                Icon(
                                  icon,
                                  size: 19,
                                  color: iconColor ?? AppColors.accent,
                                ),
                                const SizedBox(width: 8),
                              ],
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    title,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                              if (titleExtra != null) titleExtra,
                              IconButton(
                                tooltip: 'إغلاق',
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.close_rounded, size: 19),
                                onPressed: () {
                                  FocusManager.instance.primaryFocus?.unfocus();
                                  Navigator.of(dialogContext).pop();
                                },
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
          ),
        ),
      );
    },
  );
}

/// آخر إشعار معروض فوق نافذة — يُمزق عند إشعار جديد فلا تتراكم الرسائل
/// The last notice shown above a dialog — dismissed when a new one arrives.
OverlayEntry? _activeDialogMessage;

/// إشعار يظهر **فوق** النافذة المنبثقة: SnackBar الجذر يرسم خلف حاجز النافذة فلا يُرى
/// A notice **above** the open dialog: the root SnackBar draws behind the barrier, unseen.
void showTailoringDialogMessage(
  BuildContext context,
  String message, {
  bool error = true,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);

  if (overlay == null) return;

  if (_activeDialogMessage != null && _activeDialogMessage!.mounted) {
    _activeDialogMessage!.remove();
  }

  late final OverlayEntry entry;
  var removed = false;

  void remove() {
    if (removed) return;
    removed = true;

    if (identical(_activeDialogMessage, entry)) {
      _activeDialogMessage = null;
    }

    if (entry.mounted) entry.remove();
  }

  entry = OverlayEntry(
    builder:
        (ctx) => Positioned(
          left: 16,
          right: 16,
          // فوق الكيبورد إن كان مفتوحاً / above the keyboard when it is open.
          bottom: MediaQuery.viewInsetsOf(ctx).bottom + 18,
          child: IgnorePointer(
            child: Material(
              color: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: error ? AppColors.error : AppColors.warning,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 10,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
  );

  overlay.insert(entry);
  _activeDialogMessage = entry;
  Timer(const Duration(seconds: 3), remove);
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
            // سطر واحد: النص يتقلص ليتسع ولا ينقسم إلى أسطر
            // One line: the value shrinks to fit and never wraps.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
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
          ),
        ],
      ),
    );
  }
}
