import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';

/// شريط النوافذ المفتوحة — جهة اليمين في واجهة الإنشاء المتعدد.
/// The open-windows rail — the right side of the multi-window creation UI.
///
/// ── وضع مطوي صغير (52px) يعرض رقم كل نافذة ونقطة تحذير إن كانت غير محفوظة،
///    ووضع مفتوح (200px) يضيف العنوان وزر الإغلاق. زر التبديل الدائري في منتصف
///    الحد الفاصل ملاصق لإطار الشريط من جهة واجهة الإنشاء.
/// ── A small collapsed mode (52px) shows each window number and an unsaved
///    warning dot; open mode (200px) adds the title and per-window close button.
///    The circular toggle sits midway on the boundary, attached from the creation side.
///
/// الجلسات تمرّ كسجلات خفيفة حتى لا يعرف الشريط شيئًا عن حالة النافذة الداخلية —
/// العزل كامل والمضيف وحده يملك الحقيقة.
/// Sessions pass as light records so the rail knows nothing of the window's inner
/// state — isolation is full and only the host owns the truth.
class MultiInvoiceRail extends StatelessWidget {
  /// سجل نافذة: `id` داخلي و`label` للعرض و`dirty` للتعديلات غير المحفوظة.
  /// A window record: internal `id`, display `label`, and the unsaved `dirty` flag.
  final List<({String id, String label, bool dirty})> sessions;

  /// فهرس النافذة النشطة / the active window's index.
  final int activeIndex;

  /// هل الشريط مفتوح (200px) أم مطوي (52px)؟
  /// Is the rail open (200px) or collapsed (52px)?
  final bool open;

  final void Function(int index) onSelect;
  final void Function(String id) onClose;
  final VoidCallback onAdd;

  /// فتح قائمة المسودات المحفوظة — يُخفى الزر إن لم يُمرَّر.
  /// Open the saved-drafts list — the button is hidden when null.
  final VoidCallback? onDrafts;

  const MultiInvoiceRail({
    super.key,
    required this.sessions,
    required this.activeIndex,
    required this.open,
    required this.onSelect,
    required this.onClose,
    required this.onAdd,
    this.onDrafts,
  });

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    final onPrimary = Theme.of(context).colorScheme.onPrimary;
    return AnimatedContainer(
      key: const Key('multi-invoice-rail'),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: surface,
        border: Border(left: BorderSide(color: AppColors.border)),
      ),
      child: Center(
        child: ListView.builder(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 6),
          itemCount: sessions.length + 1,
          itemBuilder: (context, index) {
            if (index == sessions.length) {
              final draftsButton =
                  onDrafts == null
                      ? null
                      : Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        child:
                            open
                                ? SizedBox(
                                  height: 36,
                                  child: OutlinedButton.icon(
                                    key: const Key('rail-drafts'),
                                    onPressed: onDrafts,
                                    icon: const Icon(
                                      Icons.drafts_outlined,
                                      size: 16,
                                    ),
                                    label: const Text(
                                      'المسودات',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  ),
                                )
                                : IconButton(
                                  key: const Key('rail-drafts'),
                                  onPressed: onDrafts,
                                  tooltip: 'المسودات المحفوظة',
                                  icon: const Icon(
                                    Icons.drafts_outlined,
                                    size: 20,
                                  ),
                                ),
                      );
              final addButton = Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 3,
                ),
                child:
                    open
                        ? SizedBox(
                          height: 36,
                          child: OutlinedButton.icon(
                            key: const Key('rail-add'),
                            onPressed: onAdd,
                            icon: const Icon(Icons.add_rounded, size: 16),
                            label: const Text(
                              'نافذة جديدة',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        )
                        : IconButton(
                          key: const Key('rail-add'),
                          onPressed: onAdd,
                          tooltip: 'نافذة إنشاء جديدة',
                          icon: const Icon(Icons.add_rounded, size: 20),
                        ),
              );

              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [if (draftsButton != null) draftsButton, addButton],
              );
            }

            final session = sessions[index];
            final selected = index == activeIndex;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              child: Material(
                color: selected ? AppColors.primary : surface,
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  key: Key('rail-tab-${session.id}'),
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => onSelect(index),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: selected ? AppColors.primary : AppColors.border,
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 6,
                    ),
                    child:
                        open
                            ? Row(
                              children: [
                                _WindowBadge(
                                  index: index + 1,
                                  selected: selected,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    session.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color:
                                          selected
                                              ? onPrimary
                                              : AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                                if (session.dirty)
                                  _DirtyDot(
                                    selected: selected,
                                    id: session.id,
                                  ),
                                const SizedBox(width: 4),
                                _CloseChip(
                                  id: session.id,
                                  selected: selected,
                                  onClose: onClose,
                                ),
                              ],
                            )
                            : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _WindowBadge(
                                  index: index + 1,
                                  selected: selected,
                                ),
                                const SizedBox(height: 3),
                                if (session.dirty)
                                  _DirtyDot(id: session.id),
                              ],
                            ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// شارة رقم النافذة / the window's number badge.
class _WindowBadge extends StatelessWidget {
  final int index;
  final bool selected;
  const _WindowBadge({required this.index, required this.selected});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color:
            selected
                ? Theme.of(context).colorScheme.onPrimary.withValues(
                  alpha: 0.25,
                )
                : null,
        border:
            selected
                ? null
                : Border.all(color: AppColors.primary, width: 1.2),
      ),
      child: Text(
        '$index',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color:
              selected
                  ? Theme.of(context).colorScheme.onPrimary
                  : AppColors.primary,
        ),
      ),
    );
  }
}

/// نقطة «تعديلات غير محفوظة» / the "unsaved changes" dot.
class _DirtyDot extends StatelessWidget {
  final String id;
  final bool selected;
  const _DirtyDot({required this.id, this.selected = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: Key('dirty-dot-$id'),
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? AppColors.warning : AppColors.error,
      ),
    );
  }
}

/// زر إغلاق النافذة الصغير / the window's small close chip.
class _CloseChip extends StatelessWidget {
  final String id;
  final bool selected;
  final void Function(String id) onClose;
  const _CloseChip({
    required this.id,
    required this.selected,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: Key('rail-close-$id'),
      borderRadius: BorderRadius.circular(6),
      onTap: () => onClose(id),
      child: Icon(
        Icons.close_rounded,
        size: 15,
        color:
            selected
                ? Theme.of(context).colorScheme.onPrimary
                : AppColors.textPrimary,
      ),
    );
  }
}
