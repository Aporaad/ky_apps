import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/production_models.dart';

/// يفتح منتقي القصاص الجديد ويعيد الاختيار أو null عند الإلغاء
/// Opens the destination-cutter picker and returns the choice, or null on cancel.
Future<ProductionWorker?> showCutterPickerDialog({
  required BuildContext context,
  required List<ProductionWorker> workers,
  required int currentCutterNo,
}) {
  return showDialog<ProductionWorker>(
    context: context,
    barrierDismissible: true,
    builder: (_) => _CutterPickerDialog(
      workers: workers,
      currentCutterNo: currentCutterNo,
    ),
  );
}

class _CutterPickerDialog extends StatefulWidget {
  final List<ProductionWorker> workers;
  final int currentCutterNo;

  const _CutterPickerDialog({
    required this.workers,
    required this.currentCutterNo,
  });

  @override
  State<_CutterPickerDialog> createState() => _CutterPickerDialogState();
}

class _CutterPickerDialogState extends State<_CutterPickerDialog> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.sizeOf(context);
    final term = _searchController.text.trim();
    final workers = widget.workers
        .where((worker) => worker.no != widget.currentCutterNo)
        .where((worker) => term.isEmpty || worker.name.contains(term))
        .toList(growable: false);

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 640, maxHeight: media.height * 0.8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.person_search_rounded, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'اختر القصاص الجديد',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'إغلاق',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              TextField(
                key: const ValueKey('cutter-picker-search'),
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                textDirection: TextDirection.rtl,
                style: const TextStyle(fontSize: 12),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'ابحث باسم القصاص…',
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  suffixIcon: term.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'مسح البحث',
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.close_rounded, size: 16),
                        ),
                  filled: true,
                  fillColor: AppColors.surfaceSubtle,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: workers.isEmpty
                    ? Center(
                        child: Text(
                          term.isEmpty
                              ? 'لا يوجد قصاص آخر متاح للتحويل'
                              : 'لا توجد نتائج مطابقة',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: workers.length,
                        separatorBuilder: (_, _) => Divider(
                          height: 1,
                          color: AppColors.border.withValues(alpha: 0.55),
                        ),
                        itemBuilder: (context, index) {
                          final worker = workers[index];
                          return ListTile(
                            dense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                            ),
                            leading: Icon(
                              Icons.content_cut_rounded,
                              color: AppColors.primary,
                              size: 19,
                            ),
                            title: Text(
                              worker.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            subtitle: worker.pieces > 0
                                ? Text(
                                    '${worker.pieces} قطعة عند القصاص',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: AppColors.textMuted,
                                    ),
                                  )
                                : null,
                            trailing: Icon(
                              Icons.chevron_left_rounded,
                              color: AppColors.textMuted,
                            ),
                            onTap: () => Navigator.of(context).pop(worker),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
