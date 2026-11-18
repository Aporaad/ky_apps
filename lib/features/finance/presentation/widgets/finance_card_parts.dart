import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/finance_parse.dart';

export '../../data/models/finance_parse.dart' show financeDisplayDate;

/// Wrapping labels and bounded numeric text keep narrow RTL cards readable.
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
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: AppColors.border),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: (color ?? AppColors.primary).withValues(alpha: .08),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      label,
      softWrap: true,
      style: Theme.of(
        context,
      ).textTheme.labelMedium?.copyWith(color: color ?? AppColors.primary),
    ),
  );
}

class FinanceAmount extends StatelessWidget {
  final double amount;
  final String currency;
  const FinanceAmount({super.key, required this.amount, this.currency = ''});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        currency.isEmpty ? 'الإجمالي' : 'الإجمالي ($currency)',
        softWrap: true,
      ),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          financeNumber(amount),
          textDirection: TextDirection.ltr,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: AppColors.primary,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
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
