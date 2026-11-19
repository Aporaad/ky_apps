import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/finance_parse.dart';

export '../../data/models/finance_parse.dart' show financeDisplayDate;

/// Wrapping labels and bounded numeric text keep narrow RTL cards readable.
/// البطاقة مضغوطة عمودياً: حشو قليل وسطر واحد لكل مجموعة، لأن القائمة قد تحمل مئات القيود.
/// The frame is deliberately tight — little padding and one line per group — because a list may
/// carry hundreds of entries and the card used to cost six lines each.
class FinanceCardFrame extends StatelessWidget {
  final VoidCallback onTap;
  final List<Widget> children;
  const FinanceCardFrame({
    super.key,
    required this.onTap,
    required this.children,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: BorderSide(color: AppColors.border),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: children,
        ),
      ),
    ),
  );
}

class FinanceBadge extends StatelessWidget {
  final String label;
  final Color? color;
  const FinanceBadge(this.label, {super.key, this.color});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: (color ?? AppColors.primary).withValues(alpha: .08),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      label,
      softWrap: true,
      style: Theme.of(
        context,
      ).textTheme.labelSmall?.copyWith(
        color: color ?? AppColors.primary,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

/// المبلغ في سطر واحد: تسمية صغيرة ثم رقم لا يتجاوز مكانه — كان عموداً من سطرين
/// The amount on a single line: a small caption, then a figure that never outgrows its slot.
class FinanceAmount extends StatelessWidget {
  final double amount;
  final String currency;
  const FinanceAmount({super.key, required this.amount, this.currency = ''});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.end,
    children: [
      Flexible(
        child: Text(
          currency.isEmpty ? 'الإجمالي' : 'الإجمالي ($currency)',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
        ),
      ),
      const SizedBox(width: 4),
      Flexible(
        fit: FlexFit.tight,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerEnd,
          child: Text(
            financeNumber(amount),
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
        ),
      ),
    ],
  );
}

/// أيقونة إجراء داخل البطاقة — `IconButton` الافتراضي بارتفاع 48بك كان يضاعف طول البطاقة
/// A card action icon. The default `IconButton` is 48px tall, which alone doubled the card's
/// height once three of them sat under the text.
class FinanceActionIcon extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final Color? color;
  final VoidCallback? onPressed;
  const FinanceActionIcon({
    super.key,
    required this.tooltip,
    required this.icon,
    this.color,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    color: color,
    onPressed: onPressed,
    iconSize: 19,
    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
    constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
    visualDensity: VisualDensity.compact,
    icon: Icon(icon),
  );
}

/// سطر تعريف مختصر: «عنوان: قيمة» بعدة مقاطع في سطر واحد يُقتطع عند الضيق
/// A compact identity line: several «label: value» segments in one row, ellipsised when narrow.
class FinanceMetaLine extends StatelessWidget {
  final List<String> parts;
  final Widget? trailing;
  const FinanceMetaLine({super.key, required this.parts, this.trailing});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          parts.join('  •  '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
        ),
      ),
      if (trailing != null) trailing!,
    ],
  );
}

Future<bool> confirmFinanceAction(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  bool destructive = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: Text(title),
            scrollable: true,
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('إلغاء'),
              ),
              TextButton(
                style:
                    destructive
                        ? TextButton.styleFrom(foregroundColor: AppColors.error)
                        : null,
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(action),
              ),
            ],
          ),
    ) ==
    true;
