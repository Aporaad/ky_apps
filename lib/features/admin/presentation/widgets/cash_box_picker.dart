import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/models/cash_box_model.dart';
import '../providers/cash_boxes_provider.dart';

/// فاتحة اختيار الصندوق النقدي الافتراضي للمستخدم
/// The picker sheet for the user's default cash box.
///
/// تعرض صناديق النظام النقدية وحدها (نطاق 121 في `CHART_ACC`) من مسار محروس بصلاحيات إدارة
/// المستخدمين، فلا تشترط صلاحية محاسبية على من يدير المستخدمين. والبحث محلي: القائمة عشرة صفوف
/// اليوم، وجولة شبكة لكل حرف كانت ستُبطئ الاختيار بلا فائدة.
/// It lists the system's cash boxes only (the 121 range of `CHART_ACC`) from a route guarded by
/// user-administration grants, so managing users needs no accounting grant. Search is local: the
/// list is ten rows today, and a network round-trip per keystroke would only slow the pick down.
class CashBoxPickerSheet extends ConsumerStatefulWidget {
  /// الصندوق المحفوظ حالياً — يُظلَّل في القائمة ليعرف المستخدم أين يقف
  /// The currently stored box, highlighted in the list so the user knows where they stand.
  final int? selected;

  /// ينادى بالصندوق المختار، أو `null` عند اختيار «بدون صندوق»
  /// Called with the chosen box, or `null` when "no box" is chosen.
  final ValueChanged<CashBoxModel?> onSelected;

  const CashBoxPickerSheet({
    required this.onSelected,
    this.selected,
    super.key,
  });

  @override
  ConsumerState<CashBoxPickerSheet> createState() => _CashBoxPickerSheetState();
}

class _CashBoxPickerSheetState extends ConsumerState<CashBoxPickerSheet> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final boxesState = ref.watch(cashBoxesProvider);

    return Padding(
      // مساحة لوحة المفاتيح حتى لا يحجب الإدخالُ آخرَ السطور
      // Keyboard space so the input never hides the last rows.
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.7,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'اختر الصندوق النقدي',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                  style: IconButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(32, 32),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'صناديق النظام النقدية فقط — الصندوق المختار يُحفظ صندوقاً افتراضياً للمستخدم',
              style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'بحث باسم الصندوق أو رقمه...',
                hintStyle: const TextStyle(fontSize: 13),
                prefixIcon: const Icon(Icons.search, size: 18),
                filled: true,
                fillColor: AppColors.background,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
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
            Expanded(
              child: boxesState.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, __) => _PickerMessage(
                  icon: Icons.cloud_off_rounded,
                  message: 'تعذّر تحميل الصناديق النقدية',
                  actionLabel: 'إعادة المحاولة',
                  onAction: () => ref.invalidate(cashBoxesProvider),
                ),
                data: (boxes) => boxes.isEmpty
                    ? const _PickerMessage(
                        icon: Icons.account_balance_wallet_outlined,
                        message: 'لا توجد صناديق نقدية معرّفة في النظام',
                      )
                    : _buildList(boxes),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// القائمة بعد الفلترة المحلية + صفّ «بدون صندوق» في الأعلى
  /// The locally filtered list, with the "no box" row on top.
  Widget _buildList(List<CashBoxModel> boxes) {
    final query = _searchCtrl.text.trim().toLowerCase();
    final filtered = query.isEmpty
        ? boxes
        : boxes
              .where(
                (box) =>
                    box.accName.toLowerCase().contains(query) ||
                    box.accNo.toString().contains(query),
              )
              .toList(growable: false);

    return ListView.separated(
      // صفّ «بدون صندوق» جزء من القائمة لا خارجه، فيبقى الاثنان في تمريرة تمرير واحدة
      // The "no box" row lives inside the list, so both scroll in one pass.
      itemCount: filtered.length + 1,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (ctx, idx) {
        if (idx == 0) {
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 2,
            ),
            leading: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.textMuted.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.block_rounded,
                size: 18,
                color: AppColors.textMuted,
              ),
            ),
            title: const Text(
              'بدون صندوق افتراضي',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
            ),
            subtitle: const Text(
              'إلغاء ربط المستخدم بأي صندوق',
              style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
            ),
            trailing: widget.selected == null
                ? Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: AppColors.primary,
                  )
                : null,
            onTap: () => widget.onSelected(null),
          );
        }

        final box = filtered[idx - 1];
        final isSelected = box.accNo == widget.selected;

        return ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 2,
          ),
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              Icons.account_balance_wallet_outlined,
              size: 18,
              color: AppColors.primary,
            ),
          ),
          title: Text(
            box.accName.isEmpty ? 'حساب ${box.accNo}' : box.accName,
            style: TextStyle(
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
              fontSize: 13.5,
              color: isSelected ? AppColors.primary : AppColors.textPrimary,
            ),
          ),
          subtitle: Text(
            'رقم: ${box.accNo}',
            style: const TextStyle(
              fontSize: 11.5,
              color: AppColors.textMuted,
            ),
          ),
          trailing: isSelected
              ? Icon(
                  Icons.check_circle_rounded,
                  size: 18,
                  color: AppColors.primary,
                )
              : null,
          onTap: () => widget.onSelected(box),
        );
      },
    );
  }
}

/// رسالة حالة داخل الفاتحة: خطأ قابل لإعادة المحاولة أو قائمة فارغة
/// A state message inside the sheet: a retryable error or an empty list.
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
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 34, color: AppColors.textMuted),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, height: 1.5),
            ),
            if (onAction != null) ...[
              const SizedBox(height: 10),
              FilledButton.tonal(
                onPressed: onAction,
                child: Text(actionLabel ?? 'إعادة المحاولة'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// فتح فاتحة اختيار الصندوق النقدي فوق الشاشة الحالية
/// Opens the cash-box picker over the current screen.
Future<void> showCashBoxPicker(
  BuildContext context, {
  required ValueChanged<CashBoxModel?> onSelected,
  int? selected,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => CashBoxPickerSheet(
      selected: selected,
      onSelected: (box) {
        Navigator.pop(ctx);
        onSelected(box);
      },
    ),
  );
}
