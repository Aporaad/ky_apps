import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../data/models/production_models.dart';
import '../../domain/production_sections.dart';
import '../providers/production_line_providers.dart';

/// ورقة قطع الفاتورة — تحديد جزئي وعملية على القطع المختارة
/// The invoice pieces sheet — partial selection and an action on the chosen pieces.
Future<bool?> showProductionPiecesSheet(
  BuildContext context, {
  required ProductionSection section,
  required ProductionInvoice invoice,
  required DateTime date,
  int? workerNo,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _PiecesSheet(
      section: section,
      invoice: invoice,
      date: date,
      workerNo: workerNo,
    ),
  );
}

class _PiecesSheet extends ConsumerStatefulWidget {
  final ProductionSection section;
  final ProductionInvoice invoice;
  final DateTime date;
  final int? workerNo;

  const _PiecesSheet({
    required this.section,
    required this.invoice,
    required this.date,
    required this.workerNo,
  });

  @override
  ConsumerState<_PiecesSheet> createState() => _PiecesSheetState();
}

class _PiecesSheetState extends ConsumerState<_PiecesSheet> {
  final Set<int> _selected = {};
  bool _initialized = false;

  @override
  Widget build(BuildContext context) {
    final args = ProductionPiecesArgs(
      section: widget.section.id,
      ohid: widget.invoice.ohid,
      workerNo: widget.workerNo,
    );
    final piecesAsync = ref.watch(productionPiecesProvider(args));
    final mutation = ref.watch(productionMutationsProvider);
    final busy = mutation.isLoading;

    return FractionallySizedBox(
      heightFactor: 0.9,
      child: Material(
        color: AppColors.background,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            _header(context),
            Expanded(
              child: piecesAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      '$error',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: AppColors.error),
                    ),
                  ),
                ),
                data: (pieces) {
                  if (!_initialized) {
                    _initialized = true;
                    final ids = pieces.map((piece) => piece.ohdid).toSet();
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) setState(() => _selected.addAll(ids));
                    });
                  }

                  if (pieces.isEmpty) {
                    return const Center(
                      child: Text(
                        'لا توجد قطع في هذه الحالة',
                        style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                    itemCount: pieces.length,
                    itemBuilder: (context, index) {
                      final piece = pieces[index];
                      final checked = _selected.contains(piece.ohdid);

                      return Container(
                        margin: const EdgeInsets.only(bottom: 7),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: checked
                                ? AppColors.primary.withValues(alpha: 0.45)
                                : AppColors.border.withValues(alpha: 0.7),
                          ),
                        ),
                        child: CheckboxListTile(
                          value: checked,
                          onChanged: (value) {
                            setState(() {
                              if (value == true) {
                                _selected.add(piece.ohdid);
                              } else {
                                _selected.remove(piece.ohdid);
                              }
                            });
                          },
                          controlAffinity: ListTileControlAffinity.leading,
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                          title: Text(
                            '${piece.clothName ?? 'قماش'} · ${piece.colorLabel}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            [
                              if (piece.styleName != null) piece.styleName!,
                              if (piece.clothType != null) piece.clothType!,
                              piece.measurements,
                              'عدد ${piece.qty}',
                              if (piece.gabzorHand) 'غبزور يد',
                              if (piece.tatryzIn) 'تطريز',
                            ].join(' · '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            _footer(context, busy),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(
          bottom: BorderSide(color: AppColors.border.withValues(alpha: 0.7)),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.section.title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  '${widget.invoice.displayBillNo} · ${widget.invoice.custName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: () {
              final ids = ref
                  .read(
                    productionPiecesProvider(
                      ProductionPiecesArgs(
                        section: widget.section.id,
                        ohid: widget.invoice.ohid,
                        workerNo: widget.workerNo,
                      ),
                    ),
                  )
                  .value
                  ?.map((piece) => piece.ohdid)
                  .toSet() ??
                  {};
              setState(() {
                if (_selected.length == ids.length) {
                  _selected.clear();
                } else {
                  _selected
                    ..clear()
                    ..addAll(ids);
                }
              });
            },
            icon: const Icon(Icons.select_all_rounded, size: 16),
            label: const Text('الكل', style: TextStyle(fontSize: 11)),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _footer(
    BuildContext context,
    bool busy,
  ) {
    final needsWorker = widget.section.needsWorker;
    final workerMissing = needsWorker && widget.workerNo == null;
    final canAct = _selected.isNotEmpty && !workerMissing;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.border.withValues(alpha: 0.7)),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text(
                'المحدد: ${_selected.length} قطعة',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              if (workerMissing)
                const Text(
                  'اختر العامل أولاً',
                  style: TextStyle(fontSize: 10.5, color: AppColors.warning),
                ),
            ],
          ),
          const SizedBox(height: 8),
          PermissionGate(
            code: widget.section.actionCode,
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: canAct && !busy ? _runAction : null,
                icon: busy
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.play_arrow_rounded, size: 18),
                label: Text(
                  widget.section.actionLabel,
                  style: TextStyle(fontSize: 12.5),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _runAction() async {
    final repository = ref.read(productionLineRepositoryProvider);
    final mutations = ref.read(productionMutationsProvider.notifier);
    final items = <Map<String, dynamic>>[
      {'ohid': widget.invoice.ohid, 'ohdids': _selected.toList()},
    ];

    final result = switch (widget.section.kind) {
      ProductionSectionKind.approval => await mutations.run(
        () => repository.approve(
          items: items,
          pieces: [
            for (final ohdid in _selected)
              {'ohid': widget.invoice.ohid, 'ohdid': ohdid},
          ],
        ),
      ),
      ProductionSectionKind.delivery => await mutations.run(
        () => repository.deliver(
          cutterNo: widget.workerNo!,
          items: items,
        ),
      ),
      ProductionSectionKind.receipt => await mutations.run(
        () => repository.receive(
          cutterNo: widget.workerNo!,
          date: _isoDate(widget.date),
          items: items,
        ),
      ),
      ProductionSectionKind.transfer => null,
      ProductionSectionKind.planned => null,
    };

    if (!mounted) return;

    if (result != null) {
      Navigator.of(context).pop(true);
      return;
    }

    final error = ref.read(productionMutationsProvider).error;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error?.toString() ?? 'تعذر تنفيذ العملية'),
        backgroundColor: AppColors.error,
      ),
    );
  }
}

String _isoDate(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}
