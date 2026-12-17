import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../domain/production_sections.dart';
import '../providers/production_line_providers.dart';

/// نتيجة منتقي أقسام خط الإنتاج: اختيار قسم أو الخروج إلى شاشة التفصيل.
class ProductionSectionPickerResult {
  final ProductionSection? section;
  final bool exitToTailoring;

  const ProductionSectionPickerResult.selected(this.section)
    : exitToTailoring = false;

  const ProductionSectionPickerResult.exit()
    : section = null,
      exitToTailoring = true;
}

/// نافذة اختيار القسم — لا تعرض إلا الأقسام المصرّح بها.
Future<ProductionSectionPickerResult?> showProductionSectionPicker(
  BuildContext context,
) {
  return showDialog<ProductionSectionPickerResult>(
    context: context,
    barrierDismissible: true,
    builder: (_) => const _ProductionSectionPickerDialog(),
  );
}

class _ProductionSectionPickerDialog extends ConsumerWidget {
  const _ProductionSectionPickerDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authNotifierProvider);
    final summary = ref.watch(productionSummaryProvider);
    final visible = productionSections
        .where((section) => auth.can(section.viewCode))
        .toList(growable: false);

    final media = MediaQuery.sizeOf(context);

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 900,
          maxHeight: media.height * 0.82,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppColors.primary, AppColors.accent],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.alt_route_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'خط الإنتاج',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          'اختر القسم',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 20),
                    tooltip: 'إغلاق',
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (visible.isEmpty)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Column(
                    children: [
                      Icon(Icons.lock_outline_rounded, size: 36, color: AppColors.textMuted),
                      SizedBox(height: 8),
                      Text(
                        'لا تملك صلاحية على أي قسم في خط الإنتاج',
                        style: TextStyle(fontSize: 12.5, color: AppColors.textPrimary),
                      ),
                    ],
                  ),
                )
              else
                Flexible(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final columns = constraints.maxWidth < 520
                          ? 1
                          : constraints.maxWidth < 860
                          ? 2
                          : 4;

                      return GridView.builder(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          crossAxisSpacing: 9,
                          mainAxisSpacing: 9,
                          mainAxisExtent: 96,
                        ),
                        itemCount: visible.length,
                        itemBuilder: (context, index) {
                          final section = visible[index];
                          final count = summary.value?.of(section.id);

                          return _SectionTile(
                            section: section,
                            countText: section.available
                                ? (summary.isLoading
                                      ? '...'
                                      : count == null
                                      ? '—'
                                      : '${count.pieces} قطعة · ${count.invoices} فاتورة')
                                : '—',
                            onTap: section.available
                                ? () => Navigator.of(context).pop(
                                    ProductionSectionPickerResult.selected(section),
                                  )
                                : null,
                          );
                        },
                      );
                    },
                  ),
                ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).pop(
                  const ProductionSectionPickerResult.exit(),
                ),
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text('الخروج من القسم'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTile extends StatelessWidget {
  final ProductionSection section;
  final String countText;
  final VoidCallback? onTap;

  const _SectionTile({
    required this.section,
    required this.countText,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final accent = enabled ? AppColors.primary : AppColors.textMuted;

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: enabled
                  ? AppColors.border.withValues(alpha: 0.8)
                  : AppColors.border.withValues(alpha: 0.45),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: enabled ? 0.1 : 0.06),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(section.icon, size: 20, color: accent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            section.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: enabled
                                  ? AppColors.textPrimary
                                  : AppColors.textMuted,
                            ),
                          ),
                        ),
                        if (!enabled) ...[
                          const SizedBox(width: 4),
                          const ProductionSoonChip(),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      section.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 9.5, color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      countText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: enabled ? AppColors.primary : AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// شارة «قريباً» للأقسام التي لم تُنفَّذ بعد
/// The "soon" chip for stations not implemented yet.
class ProductionSoonChip extends StatelessWidget {
  const ProductionSoonChip({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
      ),
      child: const Text(
        'قريباً',
        style: TextStyle(
          fontSize: 8,
          fontWeight: FontWeight.bold,
          color: AppColors.warning,
        ),
      ),
    );
  }
}
