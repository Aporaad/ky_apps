import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// نافذة وسطية واسعة — تُستخدم لاستعراض/تعديل الرسائل وتفاصيل الاشتراك
/// A wide centred dialog — used for message view/edit and subscription details.
///
/// النمط مأخوذ من نافذة قسم التفصيل (`tailoring_centered_dialog`) لكنه محلي لهذه الميزة: لا نضيف
/// ودجت إلى `lib/core/widgets/` لأن القاعدة تقول إن `permission_gate.dart` هو المشترك الوحيد،
/// ولا نستورد ودجت ميزة أخرى من داخل ميزة.
/// The pattern follows the tailoring dialog but lives inside this feature: `lib/core/widgets/`
/// stays untouched and no feature imports another feature's widget.
Future<T?> showWideDialog<T>({
  required BuildContext context,
  required String title,
  required WidgetBuilder builder,
  IconData? icon,
  Color? iconColor,
  double maxWidth = 760,
  double maxHeightFactor = 0.86,
  Widget? bottomBar,
  bool barrierDismissible = true,
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierColor: Colors.black45,
    builder: (dialogContext) {
      final size = MediaQuery.sizeOf(dialogContext);

      return Center(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: size.width < 560 ? 10 : 24,
            vertical: 36,
          ),
          child: Material(
            color: Colors.white,
            elevation: 12,
            shadowColor: Colors.black26,
            borderRadius: BorderRadius.circular(14),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: maxWidth > size.width * 0.96 ? size.width * 0.96 : maxWidth,
                maxHeight: size.height * maxHeightFactor,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      border: Border(bottom: BorderSide(color: AppColors.border)),
                    ),
                    child: Row(
                      children: [
                        if (icon != null) ...[
                          const SizedBox(width: 8),
                          Icon(icon, size: 19, color: iconColor ?? AppColors.accent),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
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
                  if (bottomBar != null)
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        border: Border(top: BorderSide(color: AppColors.border)),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      child: bottomBar,
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// بطاقة قسم داخل النوافذ — عنوان + محتوى
/// A section card inside the dialogs — title plus content.
class DialogSection extends StatelessWidget {
  const DialogSection({
    required this.title,
    required this.child,
    this.icon,
    super.key,
  });

  final String title;
  final Widget child;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: AppColors.primary),
                const SizedBox(width: 6),
              ],
              Text(
                title,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

/// صف تسمية/قيمة — النص يلتف كاملاً ولا يُخفى
/// A label/value row — the value wraps and is never truncated.
class DialogRow extends StatelessWidget {
  const DialogRow(this.label, this.value, {this.isError = false, super.key});

  final String label;
  final String value;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          ),
          Expanded(
            child: SelectableText(
              value.isEmpty ? '—' : value,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: isError ? AppColors.error : AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
