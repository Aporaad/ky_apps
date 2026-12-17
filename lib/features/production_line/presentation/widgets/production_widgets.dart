import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive.dart';
import '../../data/models/production_models.dart';
import '../../domain/production_sections.dart';

/// شريحة حالة صغيرة
/// A small status chip.
class ProductionStatusChip extends StatelessWidget {
  final String label;
  final Color color;

  const ProductionStatusChip({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}

/// شريط مؤشرات المحطة
/// The station KPI strip.
class ProductionKpiStrip extends StatelessWidget {
  final List<({String label, String value, IconData icon})> items;

  const ProductionKpiStrip({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final item in items)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(item.icon, size: 15, color: AppColors.primary),
                const SizedBox(width: 6),
                Text(
                  item.label,
                  style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
                const SizedBox(width: 6),
                Text(
                  item.value,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// شريط العاملين (القصاصون الآن)
/// The worker rail (cutters now).
class ProductionWorkerRail extends StatelessWidget {
  final String title;
  final AsyncValue<List<ProductionWorker>> workers;
  final int? selectedNo;
  final ValueChanged<int> onSelect;
  final bool horizontal;

  const ProductionWorkerRail({
    super.key,
    required this.title,
    required this.workers,
    required this.selectedNo,
    required this.onSelect,
    this.horizontal = false,
  });

  @override
  Widget build(BuildContext context) {
    if (horizontal) {
      return workers.when(
        loading: () => const SizedBox(
          height: 44,
          child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
        ),
        error: (error, _) => SizedBox(
          height: 44,
          child: Center(
            child: Text(
              '$error',
              style: TextStyle(fontSize: 11, color: AppColors.error),
            ),
          ),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const SizedBox(
              height: 44,
              child: Center(
                child: Text(
                  'لا يوجد عاملون في هذه المحطة',
                  style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
              ),
            );
          }

          return SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final worker = items[index];

                return ChoiceChip(
                  selected: worker.no == selectedNo,
                  onSelected: (_) => onSelect(worker.no),
                  label: Text(
                    '${worker.name} · ${worker.pieces}',
                    style: TextStyle(fontSize: 11),
                  ),
                );
              },
            ),
          );
        },
      );
    }

    final body = workers.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
      error: (error, _) => Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          '$error',
          style: TextStyle(fontSize: 11, color: AppColors.error),
        ),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'لا يوجد عاملون في هذه المحطة',
              style: TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          );
        }

        if (horizontal) {
          return const SizedBox.shrink();
        }

        return ListView.separated(
          padding: const EdgeInsets.all(8),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 6),
          itemBuilder: (context, index) {
            final worker = items[index];
            final selected = worker.no == selectedNo;

            return Material(
              color: selected
                  ? AppColors.primary.withValues(alpha: 0.08)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => onSelect(worker.no),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: selected
                          ? AppColors.primary.withValues(alpha: 0.5)
                          : AppColors.border.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        worker.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${worker.pieces} قطعة · ${worker.invoices} فاتورة',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                      if (worker.oldestDays != null)
                        Text(
                          'أقدم: ${worker.oldestDays} يوم',
                          style: TextStyle(
                            fontSize: 10,
                            color: AppColors.warning,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: Text(
              title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          Expanded(
            child: body,
          ),
        ],
      ),
    );
  }
}

/// بطاقة فاتورة داخل قائمة المحطة
/// An invoice card inside a station list.
class ProductionInvoiceCard extends StatelessWidget {
  final ProductionInvoice invoice;
  final bool selected;
  final bool selectable;
  final VoidCallback? onSelected;
  final VoidCallback onOpen;
  final ProductionSectionKind kind;

  const ProductionInvoiceCard({
    super.key,
    required this.invoice,
    required this.selected,
    required this.selectable,
    required this.onSelected,
    required this.onOpen,
    required this.kind,
  });

  @override
  Widget build(BuildContext context) {
    final accent = switch (kind) {
      ProductionSectionKind.approval => AppColors.info,
      ProductionSectionKind.delivery => AppColors.primary,
      ProductionSectionKind.receipt => AppColors.success,
      ProductionSectionKind.transfer => AppColors.primary,
      ProductionSectionKind.planned => AppColors.textMuted,
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.55)
              : AppColors.border.withValues(alpha: 0.75),
          width: selected ? 1.3 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (selectable)
                  Checkbox(
                    value: selected,
                    onChanged: (_) => onSelected?.call(),
                    visualDensity: VisualDensity.compact,
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              invoice.displayBillNo,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          ProductionStatusChip(
                            label: invoice.isBlocked ? invoice.kindLabel : '${invoice.pieces} قطعة',
                            color: invoice.isBlocked ? AppColors.warning : accent,
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        invoice.custName.isEmpty ? 'بدون اسم' : invoice.custName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: onOpen,
                  icon: const Icon(Icons.list_alt_rounded, size: 16),
                  label: const Text('القطع', style: TextStyle(fontSize: 11)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                _meta(Icons.event_outlined, invoice.dateTxt ?? '—'),
                if (invoice.telNo1 != null && invoice.telNo1!.trim().isNotEmpty)
                  _meta(Icons.phone_outlined, invoice.telNo1!),
                if (invoice.beneficiaryName != null &&
                    invoice.beneficiaryName!.trim().isNotEmpty &&
                    invoice.beneficiaryName != invoice.custName)
                  _meta(Icons.person_outline, invoice.beneficiaryName!),
                if (invoice.groupNo != null)
                  _meta(Icons.groups_outlined, 'مجموعة ${invoice.groupNo}'),
                if (invoice.oldestDays != null)
                  _meta(Icons.hourglass_bottom_rounded, '${invoice.oldestDays} يوم'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _meta(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: AppColors.textMuted),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
        ),
      ],
    );
  }
}

/// شريط العملية السفلي
/// The sticky action bar.
class ProductionActionBar extends StatelessWidget {
  final String summary;
  final String buttonLabel;
  final String? hint;
  final bool enabled;
  final bool busy;
  final VoidCallback onPressed;

  const ProductionActionBar({
    super.key,
    required this.summary,
    required this.buttonLabel,
    required this.enabled,
    required this.busy,
    required this.onPressed,
    this.hint,
  });

  @override
  Widget build(BuildContext context) {
    final mobile = Responsive.isMobile(context);
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          summary,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        if (hint != null && hint!.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            hint!,
            style: TextStyle(fontSize: 10.5, color: AppColors.warning),
          ),
        ],
      ],
    );

    final button = FilledButton.icon(
      onPressed: enabled && !busy ? onPressed : null,
      icon: busy
          ? const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            )
          : const Icon(Icons.play_arrow_rounded, size: 18),
      label: Text(buttonLabel, style: TextStyle(fontSize: 12.5)),
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      ),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.border.withValues(alpha: 0.8)),
        ),
      ),
      child: mobile
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                info,
                const SizedBox(height: 8),
                button,
              ],
            )
          : Row(
              children: [
                Expanded(child: info),
                const SizedBox(width: 12),
                button,
              ],
            ),
    );
  }
}
