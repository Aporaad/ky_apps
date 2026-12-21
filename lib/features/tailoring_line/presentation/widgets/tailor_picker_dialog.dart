import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/tailor_models.dart';

/// يفتح منتقي الخياط الجديد ويعيد الاختيار أو null عند الإلغاء
/// Opens the destination-tailor picker and returns the choice, or null on cancel.
Future<TailorWorker?> showTailorPickerDialog({
  required BuildContext context,
  required List<TailorWorker> workers,
  required int currentTailorNo,
}) {
  return showDialog<TailorWorker>(
    context: context,
    barrierDismissible: true,
    builder: (_) => _TailorPickerDialog(
      workers: workers,
      currentTailorNo: currentTailorNo,
    ),
  );
}

class _TailorPickerDialog extends StatefulWidget {
  final List<TailorWorker> workers;
  final int currentTailorNo;

  const _TailorPickerDialog({
    required this.workers,
    required this.currentTailorNo,
  });

  @override
  State<_TailorPickerDialog> createState() => _TailorPickerDialogState();
}

class _TailorPickerDialogState extends State<_TailorPickerDialog> {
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
        .where((worker) => worker.no != widget.currentTailorNo)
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
                      'اختر الخياط الجديد',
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
                key: const ValueKey('tailor-picker-search'),
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                textDirection: TextDirection.rtl,
                style: const TextStyle(fontSize: 12),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'ابحث باسم الخياط…',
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
                              ? 'لا يوجد خياط آخر متاح للتحويل'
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
                                    '${worker.pieces} قطعة عند الخياط',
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
