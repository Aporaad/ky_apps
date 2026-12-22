import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/models/custody_account_model.dart';
import '../providers/custody_accounts_provider.dart';

/// منتقي حسابات عهد متعدد داخل نافذة وسطية، لا ورقة سفلية.
/// A multi-select custody-account picker shown in a centered dialog, not a bottom sheet.
class CustodyAccountsPickerDialog extends ConsumerStatefulWidget {
  final Set<int> selected;

  const CustodyAccountsPickerDialog({required this.selected, super.key});

  @override
  ConsumerState<CustodyAccountsPickerDialog> createState() =>
      _CustodyAccountsPickerDialogState();
}

class _CustodyAccountsPickerDialogState
    extends ConsumerState<CustodyAccountsPickerDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  late final Set<int> _selected;

  @override
  void initState() {
    super.initState();
    _selected = {...widget.selected};
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(custodyAccountsProvider);

    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 620),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'اختر حسابات العهد',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    tooltip: 'إغلاق',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const Text(
                'الحسابات المحددة تُمنح للمستخدم كعهد',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
              const SizedBox(height: 4),
              Text(
                'المحدد: ${_selected.length}',
                style: TextStyle(fontSize: 12, color: AppColors.primary),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'بحث باسم الحساب أو رقمه...',
                  prefixIcon: const Icon(Icons.search, size: 19),
                  filled: true,
                  fillColor: AppColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: state.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (_, __) => _PickerMessage(
                    icon: Icons.cloud_off_rounded,
                    message: 'تعذّر تحميل حسابات العهد',
                    actionLabel: 'إعادة المحاولة',
                    onAction: () => ref.invalidate(custodyAccountsProvider),
                  ),
                  data: (accounts) => _buildData(accounts),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('إلغاء'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, {..._selected}),
                    child: const Text('تأكيد'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildData(List<CustodyAccountModel> accounts) {
    final knownNos = accounts.map((item) => item.boxNo).toSet();
    final orphanNos = _selected.difference(knownNos).toList()..sort();
    final query = _searchCtrl.text.trim().toLowerCase();
    final filtered = query.isEmpty
        ? accounts
        : accounts
              .where(
                (item) =>
                    item.boxName.toLowerCase().contains(query) ||
                    item.boxNo.toString().contains(query) ||
                    item.financialAccountNo?.toString().contains(query) == true,
              )
              .toList(growable: false);

    if (accounts.isEmpty && orphanNos.isEmpty) {
      return const _PickerMessage(
        icon: Icons.account_balance_wallet_outlined,
        message: 'لا توجد حسابات عهد معرّفة في النظام',
        actionLabel: 'إغلاق',
      );
    }

    if (filtered.isEmpty && orphanNos.isEmpty) {
      return const _PickerMessage(
        icon: Icons.search_off_rounded,
        message: 'لا توجد نتائج مطابقة',
      );
    }

    return ListView(
      shrinkWrap: true,
      children: [
        if (orphanNos.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 6),
            child: Text(
              'غير موجود في النظام حالياً',
              style: TextStyle(fontSize: 12, color: AppColors.warning, fontWeight: FontWeight.w700),
            ),
          ),
          ...orphanNos.map(
            (number) => CheckboxListTile(
              dense: true,
              value: _selected.contains(number),
              onChanged: (_) => _toggle(number),
              title: Text('حساب $number'),
              subtitle: const Text('محفوظ سابقاً ويمكن إزالته فقط'),
              activeColor: AppColors.primary,
              contentPadding: EdgeInsets.zero,
            ),
          ),
          if (filtered.isNotEmpty) const Divider(),
        ],
        ...filtered.map(
          (account) => CheckboxListTile(
            dense: true,
            value: _selected.contains(account.boxNo),
            onChanged: (_) => _toggle(account.boxNo),
            title: Text(account.label),
            subtitle: Text(
              'رقم العهدة: ${account.boxNo}\n'
              'الحساب المالي (ACC_ID): ${account.financialAccountNo ?? 'غير محدد'}',
            ),
            activeColor: AppColors.primary,
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ],
    );
  }

  void _toggle(int number) {
    setState(() {
      if (_selected.contains(number)) {
        _selected.remove(number);
      } else {
        _selected.add(number);
      }
    });
  }
}

/// رسالة حالة داخل النافذة مع إعادة المحاولة عند فشل الشبكة.
/// A dialog state message with retry support for network failures.
class _PickerMessage extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _PickerMessage({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 34, color: AppColors.textMuted),
            const SizedBox(height: 10),
            Text(message, textAlign: TextAlign.center),
            if (onAction != null) ...[
              const SizedBox(height: 10),
              FilledButton.tonal(onPressed: onAction, child: Text(actionLabel!)),
            ] else if (actionLabel != null) ...[
              const SizedBox(height: 10),
              FilledButton.tonal(
                onPressed: () => Navigator.pop(context),
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// فتح نافذة اختيار حسابات العهد وإعادة المجموعة عند التأكيد.
/// Open the custody picker and return the selection on confirmation.
Future<Set<int>?> showCustodyAccountsPicker(
  BuildContext context, {
  required Set<int> selected,
}) {
  return showDialog<Set<int>>(
    context: context,
    builder: (_) => CustodyAccountsPickerDialog(selected: selected),
  );
}
