import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/finance_reference_model.dart';

Future<FinanceAccount?> showCashBoxPickerDialog(
  BuildContext context, {
  required List<FinanceAccount> boxes,
  int? selectedAccNo,
}) {
  return showDialog<FinanceAccount>(
    context: context,
    builder: (_) => _CashBoxPickerDialog(boxes: boxes, selectedAccNo: selectedAccNo),
  );
}

class _CashBoxPickerDialog extends StatefulWidget {
  final List<FinanceAccount> boxes;
  final int? selectedAccNo;

  const _CashBoxPickerDialog({required this.boxes, this.selectedAccNo});

  @override
  State<_CashBoxPickerDialog> createState() => _CashBoxPickerDialogState();
}

class _CashBoxPickerDialogState extends State<_CashBoxPickerDialog> {
  final _searchController = TextEditingController();
  final _firstItemFocus = FocusNode();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    _firstItemFocus.dispose();
    super.dispose();
  }

  List<FinanceAccount> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return widget.boxes;
    return widget.boxes.where((box) {
      return box.accName.toLowerCase().contains(q) || box.accNo.toString().contains(q);
    }).toList();
  }

  void _focusFirstResult(List<FinanceAccount> results) {
    if (results.isNotEmpty) {
      _firstItemFocus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final results = _filtered;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompact = screenWidth < 520;
    final titleSize = isCompact ? 14.0 : 15.5;
    final subSize = isCompact ? 11.5 : 12.5;
    final balanceSize = isCompact ? 13.5 : 15.0;

    return Dialog(
      backgroundColor: AppColors.surface,
      insetPadding: EdgeInsets.symmetric(horizontal: isCompact ? 12 : 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 520),
        child: Padding(
          padding: EdgeInsets.all(isCompact ? 12 : 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.account_balance_wallet_rounded, color: AppColors.primary, size: isCompact ? 20 : 24),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'اختيار حساب الصندوق',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.tab): () => _focusFirstResult(results),
                },
                child: TextField(
                  controller: _searchController,
                  autofocus: true,
                  textInputAction: TextInputAction.next,
                  onChanged: (value) => setState(() => _query = value),
                  onSubmitted: (_) => _focusFirstResult(results),
                  decoration: InputDecoration(
                    hintText: 'ابحث باسم الصندوق أو رقم الحساب...',
                    isDense: true,
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          )
                        : null,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: results.isEmpty
                    ? const Center(child: Text('لا توجد صناديق مطابقة للبحث'))
                    : ListView.separated(
                        itemCount: results.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 6),
                        itemBuilder: (context, index) {
                          final box = results[index];
                          final isSelected = widget.selectedAccNo == box.accNo;
                          final currency = box.curName.trim().isNotEmpty
                              ? box.curName
                              : 'رقم ${box.curNo}';
                          return Material(
                            color: isSelected
                                ? AppColors.primary.withValues(alpha: 0.08)
                                : AppColors.background.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(10),
                            child: InkWell(
                              focusNode: index == 0 ? _firstItemFocus : null,
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => Navigator.pop(context, box),
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: isCompact ? 10 : 12,
                                  vertical: isCompact ? 8 : 10,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.primary
                                        : AppColors.primary.withValues(alpha: 0.14),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: isCompact ? 16 : 19,
                                      backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                                      child: Icon(
                                        Icons.account_balance_wallet,
                                        color: AppColors.primary,
                                        size: isCompact ? 17 : 20,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            (box.boxName?.trim().isNotEmpty ?? false)
                                                ? '${box.boxName} — ${box.accName}'
                                                : box.accName,
                                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: titleSize),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'حساب: ${box.accNo} • $currency',
                                            style: TextStyle(fontSize: subSize, color: Colors.black54),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (box.balance != null) ...[
                                      const SizedBox(width: 8),
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          Text(
                                            box.balance!.toStringAsFixed(2),
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: balanceSize,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                          Text('الرصيد', style: TextStyle(fontSize: subSize - 1, color: Colors.black54)),
                                        ],
                                      ),
                                    ],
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
        ),
      ),
    );
  }
}
