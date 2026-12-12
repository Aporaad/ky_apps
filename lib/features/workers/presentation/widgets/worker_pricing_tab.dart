import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../data/models/worker_model.dart';
import '../../data/models/worker_pricing_model.dart';
import '../providers/worker_pricing_provider.dart';
import 'worker_pricing_dialog.dart';

/// جدول تسعيرات متجاوب يعرض جميع الأعمدة ضمن عرض الشاشة.
/// Responsive pricing table that keeps every column within the available width.
class WorkerPricingTab extends ConsumerWidget {
  const WorkerPricingTab({
    required this.workerType,
    required this.workerId,
    this.readOnly = false,
    super.key,
  });

  final WorkerType workerType;
  final int? workerId;
  final bool readOnly;

  (WorkerType, int?) get _key => (workerType, workerId ?? 0);

  String get _prefix => workerType == WorkerType.cutter ? 'cutters' : 'tailors';

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref, {
    WorkerPricingModel? row,
  }) async {
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder:
          (_) => WorkerPricingDialog(
            workerType: workerType,
            workerId: workerId,
            pricingKey: _key,
            existing: row,
          ),
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    WorkerPricingModel row,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('تأكيد حذف التسعيرة'),
            content: Text(
              'هل تريد حذف التسعيرة رقم ${row.seq}؟ سيُطبّق الحذف عند حفظ التغييرات.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('حذف'),
              ),
            ],
          ),
    );
    if (confirmed == true) {
      ref.read(workerPricingProvider(_key).notifier).stageDelete(row);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(workerPricingProvider(_key));
    final rows = state.visibleRows;

    return Padding(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'التسعيرات${state.pendingCount > 0 ? ' (${state.pendingCount} معلّقة)' : ''}',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              if (!readOnly)
                PermissionGate(
                  code: '$_prefix.pricing_create',
                  child: FilledButton.icon(
                    onPressed: () => _edit(context, ref),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('إضافة'),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (state.isLoading && rows.isEmpty)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else if (state.error != null && rows.isEmpty)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(state.error!, textAlign: TextAlign.center),
                    TextButton.icon(
                      onPressed:
                          () =>
                              ref
                                  .read(workerPricingProvider(_key).notifier)
                                  .load(),
                      icon: const Icon(Icons.refresh),
                      label: const Text('إعادة المحاولة'),
                    ),
                  ],
                ),
              ),
            )
          else if (rows.isEmpty)
            const Expanded(
              child: Center(
                child: Text('لا توجد تسعيرات مؤقتة أو مسجلة لهذا العامل'),
              ),
            )
          else
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final scale = MediaQuery.textScalerOf(context).scale(1);
                  final fontSize =
                      (width /
                              (workerType == WorkerType.tailor ? 37 : 30) /
                              scale)
                          .clamp(7.5, 12.0)
                          .toDouble();
                  final columns = _columns();
                  final totalWeight = columns.fold<double>(
                    0,
                    (total, column) => total + column.weight,
                  );
                  final columnWidths = <int, TableColumnWidth>{
                    for (var index = 0; index < columns.length; index++)
                      index: FixedColumnWidth(
                        width * columns[index].weight / totalWeight,
                      ),
                  };

                  return Scrollbar(
                    thumbVisibility: true,
                    child: SingleChildScrollView(
                      child: SizedBox(
                        width: width,
                        child: Table(
                          columnWidths: columnWidths,
                          border: TableBorder.all(
                            color: AppColors.border,
                            width: 0.7,
                          ),
                          defaultVerticalAlignment:
                              TableCellVerticalAlignment.middle,
                          children: [
                            TableRow(
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                              ),
                              children:
                                  columns
                                      .map(
                                        (column) => _headerCell(
                                          column.title,
                                          fontSize: fontSize,
                                        ),
                                      )
                                      .toList(),
                            ),
                            for (var index = 0; index < rows.length; index++)
                              TableRow(
                                decoration: BoxDecoration(
                                  color:
                                      index.isEven
                                          ? Colors.white
                                          : AppColors.surfaceSubtle,
                                ),
                                children: _rowCells(
                                  context,
                                  ref,
                                  rows[index],
                                  fontSize: fontSize,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  List<_PricingColumn> _columns() => [
    const _PricingColumn('تسلسل', 0.7),
    const _PricingColumn('نوع الطلب', 1.35),
    const _PricingColumn('رقم الموديل', 0.8),
    const _PricingColumn('اسم الموديل', 1.55),
    const _PricingColumn('سعر القطعة', 1.2),
    if (workerType == WorkerType.tailor) ...[
      const _PricingColumn('أجر 1', 0.75),
      const _PricingColumn('أجر 2', 0.75),
      const _PricingColumn('أجر 3', 0.75),
    ],
    const _PricingColumn('ملاحظة', 1.35),
    if (!readOnly) const _PricingColumn('إجراء', 1.25),
  ];

  List<Widget> _rowCells(
    BuildContext context,
    WidgetRef ref,
    WorkerPricingModel row, {
    required double fontSize,
  }) => [
    _numberCell('${row.seq}', fontSize),
    _textCell(row.requestType == 5 ? '5 –زباين' : '6 –جاهز', fontSize),
    _numberCell('${row.styleNo}', fontSize),
    _textCell(row.styleName, fontSize),
    _numberCell(_money(row.piecePrice), fontSize),
    if (workerType == WorkerType.tailor) ...[
      _numberCell(_money(row.addCost1 ?? 0), fontSize),
      _numberCell(_money(row.addCost2 ?? 0), fontSize),
      _numberCell(_money(row.addCost3 ?? 0), fontSize),
    ],
    _textCell(row.notes ?? '', fontSize),
    if (!readOnly)
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 3),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 0,
          runSpacing: 0,
          children: [
            PermissionGate(
              code: '$_prefix.pricing_update',
              child: IconButton(
                tooltip: 'تعديل التسعيرة',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 22,
                  height: 26,
                ),
                onPressed: () => _edit(context, ref, row: row),
                icon: Icon(
                  Icons.edit_outlined,
                  color: AppColors.primary,
                  size: 16,
                ),
              ),
            ),
            PermissionGate(
              code: '$_prefix.pricing_delete',
              child: IconButton(
                tooltip: 'حذف التسعيرة',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 22,
                  height: 26,
                ),
                onPressed: () => _delete(context, ref, row),
                icon: const Icon(
                  Icons.delete_outline,
                  color: AppColors.error,
                  size: 16,
                ),
              ),
            ),
          ],
        ),
      ),
  ];

  Widget _headerCell(String text, {required double fontSize}) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 7),
    child: Text(
      text,
      textAlign: TextAlign.center,
      softWrap: true,
      style: TextStyle(
        color: Colors.white,
        fontSize: fontSize,
        fontWeight: FontWeight.bold,
        height: 1.15,
      ),
    ),
  );

  Widget _textCell(String text, double fontSize) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
    child: Text(
      text,
      textAlign: TextAlign.center,
      softWrap: true,
      style: TextStyle(
        color: AppColors.textPrimary,
        fontSize: fontSize,
        height: 1.2,
      ),
    ),
  );

  Widget _numberCell(String text, double fontSize) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 5),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: AppColors.textPrimary,
          fontSize: fontSize,
          height: 1.15,
        ),
      ),
    ),
  );

  String _money(double value) => value.toStringAsFixed(value % 1 == 0 ? 0 : 2);
}

class _PricingColumn {
  const _PricingColumn(this.title, this.weight);

  final String title;
  final double weight;
}
