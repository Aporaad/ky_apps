import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/finance_document_key.dart';
import '../../data/models/finance_list_query.dart';
import '../providers/finance_providers.dart';
import 'finance_filter_sheet.dart';
import 'finance_sort_sheet.dart';

/// أيقونات الشريط العلوي لأي قائمة في قسم القيود والسندات: فلترة وترتيب وتحديث
/// The top-bar icons of every entries & vouchers list: filter, sort and refresh.
///
/// ── كانت الأزرار الثلاثة داخل شريط أعلى القائمة نفسها، فتُدفن تحت الترويسة وتختفي عند
///    التمرير. صارت أيقونات في `AppBar` الشاشة، وهي دائماً مرئية وأقل ارتفاعاً.
/// ── These three controls used to sit in a strip above the list, where scrolling buried them.
///    They are now app-bar icons: always visible, and they cost the list no vertical space.
///
/// ── تُبنى الأيقونات من حالة مزوّد القائمة نفسه، فلا تحتاج ردود نداء تمرَّر عبر الشاشة.
/// ── The icons read the list notifier's own state, so no screen callbacks are threaded through.
class FinanceListActions<T> extends StatelessWidget {
  final FinanceListState<T> state;
  final FinancePagedNotifier<T> notifier;

  /// تبويب القيود أو اتجاه السندات — يحدد أي الحقول يعرضها صندوق الفلترة
  /// Which endpoint variant this list is: it decides what the filter sheet offers.
  final EntryStatus? status;
  final VoucherDirection? direction;
  const FinanceListActions({
    super.key,
    required this.state,
    required this.notifier,
    this.status,
    this.direction,
  });

  @override
  Widget build(BuildContext context) {
    final query = state.query;
    // الفلتر الافتراضي للقائمة لا يُحسب تغييراً: أيقونة الفلترة تضيء فقط حين يخرج المستخدم عنه
    // A list's own default filter is not a deviation — the icon lights up only on a real change.
    final filtered = query.filters.differsFrom(notifier.defaultFilters);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: filtered ? 'الفلاتر مفعّلة' : 'فلترة',
          color: filtered ? AppColors.primary : null,
          onPressed: state.isLoading ? null : () => _filter(context),
          icon: Icon(
            filtered ? Icons.filter_alt : Icons.filter_alt_outlined,
          ),
        ),
        IconButton(
          tooltip: 'ترتيب: ${query.sort.label}',
          color:
              query.sort != FinanceSortField.date || !query.descending
                  ? AppColors.primary
                  : null,
          onPressed: state.isLoading ? null : () => _sort(context),
          icon: Icon(
            query.descending ? Icons.south : Icons.north,
            semanticLabel: 'ترتيب',
          ),
        ),
        IconButton(
          tooltip: 'تحديث',
          onPressed: state.isLoading ? null : notifier.load,
          icon: const Icon(Icons.refresh),
        ),
      ],
    );
  }

  Future<void> _filter(BuildContext context) async {
    final value = await showModalBottomSheet<FinanceFilters>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      builder:
          (_) => FinanceFilterSheet(
            initial: state.query.filters,
            status: status,
            direction: direction,
          ),
    );
    if (value != null) await notifier.applyFilters(value);
  }

  Future<void> _sort(BuildContext context) async {
    final value = await showModalBottomSheet<FinanceSortResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      builder:
          (_) => FinanceSortSheet(
            query: state.query,
            allowName: direction != null,
          ),
    );
    if (value != null) await notifier.setSort(value.field, value.descending);
  }
}
