import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/cutting_bill_filter_options_model.dart';
import '../../data/models/cutting_bill_summary_model.dart';
import '../../data/models/tailoring_reference_model.dart';
import '../providers/tailoring_providers.dart';
import '../widgets/bill_list_tile.dart';
import '../widgets/bills_filter_sheet.dart';
import '../widgets/bills_sort_sheet.dart';
import 'cutting_bill_edit_screen.dart';
import 'cutting_bill_progress_screen.dart';
import 'cutting_bill_view_screen.dart';

/// وضع فتح القائمة: استعراض، أو اختيار فاتورة لنموذج التعديل أو للمتابعة
/// Why the list was opened: browse, or pick a bill for the edit form or the progress screen.
///
/// القائمة واحدة في المواضع الثلاثة — تكرارها ثلاث مرات كان سيثلاث البحث والفلترة والصفحات.
/// One list serves all three entry points; tripling it would triple search, filtering and paging.
enum CuttingBillsListMode {
  view,
  editPicker,
  progressPicker;

  String get title => switch (this) {
    CuttingBillsListMode.view => 'فواتير التفصيل',
    CuttingBillsListMode.editPicker => 'اختر فاتورة للتعديل',
    CuttingBillsListMode.progressPicker => 'اختر فاتورة للمتابعة',
  };

  String get subtitle => switch (this) {
    CuttingBillsListMode.view => 'استعراض فواتير التفصيل مع الفلترة والفرز',
    CuttingBillsListMode.editPicker => 'حدّد الفاتورة التي تريد تعديل بياناتها',
    CuttingBillsListMode.progressPicker => 'حدّد الفاتورة لتتابع سيرها',
  };
}

/// قائمة فواتير التفصيل — البحث والفلترة الموسّعة والفرز والتصفح اللانهائي
/// The cutting-bill list — search, extended filtering, sorting and infinite paging.
///
/// مصدرها `ACCOUNTS.CUTTING_SALES_BILL_VIEW` حصراً، وهي تُسقط أي فاتورة بلا قصّاص أو
/// خيّاط (نحو 20% تغطية)؛ لذلك تُعرض ملاحظة صريحة في رأس القائمة وحالة فراغ تفسيرية.
/// Its source is `ACCOUNTS.CUTTING_SALES_BILL_VIEW` alone, which drops any bill lacking a
/// cutter or tailor (~20% coverage). A plain note in the list header and an explanatory
/// empty state keep that limit visible instead of silently hiding bills.
class CuttingBillsListScreen extends ConsumerStatefulWidget {
  final CuttingBillsListMode mode;

  const CuttingBillsListScreen({
    super.key,
    this.mode = CuttingBillsListMode.view,
  });

  @override
  ConsumerState<CuttingBillsListScreen> createState() =>
      _CuttingBillsListScreenState();
}

class _CuttingBillsListScreenState
    extends ConsumerState<CuttingBillsListScreen> {
  bool get _isEditPicker => widget.mode == CuttingBillsListMode.editPicker;

  CuttingBillsListState get _listState =>
      _isEditPicker
          ? ref.watch(tailoringEditBillsListProvider)
          : ref.watch(cuttingBillsListProvider);

  CuttingBillsListNotifier get _listNotifier =>
      _isEditPicker
          ? ref.read(tailoringEditBillsListProvider.notifier)
          : ref.read(cuttingBillsListProvider.notifier);

  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);

    // المزود يعيش خارج الشاشة، فالتحميل الأول يُطلب صراحة عند كل فتح كي لا تُعرض قائمة
    // قديمة بحث سابق ما زال مطبّقاً عليها.
    //
    // لم يعد الأمر مجرد جلب: الحالة نفسها تُصفَّر أولاً. كان `_searchCtrl.text = state.query`
    // هو ما يُبقي «خالد» مكتوباً في الحقل بعد كل خروج ورجوع، لأن المزود
    // غير `autoDispose` يبقي نص آخر بحث في الذاكرة طوال الجلسة.
    // The provider outlives the screen, so a first load runs on every open.
    //
    // But that alone was no longer enough: `_searchCtrl.text = state.query` is what
    // kept "خالد" printed in the field after every exit and return, because a
    // non-autoDispose provider held the last search text for the whole session.
    // Wiping the state first is what actually fixes the sticky search.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final notifier = _listNotifier;
      notifier.resetTransient();
      // الحقل يبدأ فارغاً دائماً بعد التصفير — لا نسخة من بحثٍ سابق.
      // The field always starts empty after the wipe — no ghost of a past search.
      _searchCtrl.clear();
      notifier.load();
    });
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  /// تحميل الصفحة التالية قبل الوصول إلى آخر عنصر بهامش صغير
  /// Load the next page shortly before reaching the end.
  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final remaining =
        _scrollCtrl.position.maxScrollExtent - _scrollCtrl.position.pixels;
    if (remaining < 320) {
      _listNotifier.loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = _listState;
    // أسماء مراحل السير للشرائح النشطة — من القاموس نفسه الذي يغذي لوحة الفلترة.
    // Workflow stage names for the active chips — from the same dictionary feeding the sheet.
    final reference = ref.watch(tailoringReferenceProvider).value;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            const Icon(
              Icons.receipt_long_rounded,
              color: Color(0xFFD97706),
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.mode.title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    widget.mode.subtitle,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => _listNotifier.refresh(),
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'تحديث',
          ),
        ],
      ),
      body: Column(
        children: [
          _buildSearchBar(state, reference),
          Expanded(child: _buildContent(state)),
        ],
      ),
    );
  }

  /// شريط البحث + زرا الفلترة والفرز + شرائح الفلاتر النشطة + سطر العدد
  /// The search bar, the filter/sort buttons, the active-filter chips and the count line.
  Widget _buildSearchBar(
    CuttingBillsListState state,
    TailoringReference? reference,
  ) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Column(
        children: [
          TextField(
            controller: _searchCtrl,
            onChanged: (q) => _listNotifier.search(q),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              hintText:
                  'رقم الفاتورة / الرقم اليدوي / رقم الطلب / العميل / الهاتف / المستفيد',
              hintStyle: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon:
                  _searchCtrl.text.isEmpty
                      ? null
                      : IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          _listNotifier.search('');
                        },
                      ),
              filled: true,
              fillColor: AppColors.surfaceSubtle,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppColors.primary, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              // زر الفلترة الموسّعة — شارة بعدد الفلاتر النشطة
              // The extended filter button — a badge with the active-filter count.
              OutlinedButton.icon(
                onPressed: _openFilterSheet,
                icon: const Icon(Icons.filter_alt_rounded, size: 16),
                label: Text(
                  state.hasActiveFilters
                      ? 'فلترة (${state.activeFilterCount})'
                      : 'فلترة',
                  style: const TextStyle(fontSize: 11.5),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor:
                      state.hasActiveFilters
                          ? AppColors.primary
                          : AppColors.textSecondary,
                  side: BorderSide(
                    color:
                        state.hasActiveFilters
                            ? AppColors.primary
                            : AppColors.border,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  visualDensity: VisualDensity.compact,
                ),
              ),
              const SizedBox(width: 6),
              // زر تصنيف الفاتورة — قائمة منسدلة سريعة (عادية - موقفة - ملغية - معلقة - الكل)
              PopupMenuButton<int?>(
                onSelected: (kind) => _listNotifier.setBillKind(kind),
                itemBuilder:
                    (_) => [
                      for (final entry in const <int?, String>{
                        1: 'عادية',
                        2: 'موقفة',
                        3: 'ملغية',
                        4: 'معلقة',
                        null: 'الكل',
                      }.entries)
                        PopupMenuItem<int?>(
                          value: entry.key,
                          child: Row(
                            children: [
                              if (state.billKind == entry.key)
                                Icon(
                                  Icons.check_rounded,
                                  size: 16,
                                  color: AppColors.primary,
                                )
                              else
                                const SizedBox(width: 16),
                              const SizedBox(width: 8),
                              Text(
                                entry.value,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight:
                                      state.billKind == entry.key
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color:
                          state.billKind != null
                              ? AppColors.primary
                              : AppColors.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'النوع: ${cuttingBillKindName(state.billKind) ?? 'الكل'}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color:
                              state.billKind != null
                                  ? AppColors.primary
                                  : AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.arrow_drop_down_rounded,
                        size: 16,
                        color:
                            state.billKind != null
                                ? AppColors.primary
                                : AppColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              // زر الفرز — يعرض الحقل الحالي واتجاهه
              // The sort button — shows the current field and its direction.
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _openSortSheet,
                  icon: Icon(
                    state.sortDesc
                        ? Icons.arrow_downward_rounded
                        : Icons.arrow_upward_rounded,
                    size: 14,
                  ),
                  label: Text(
                    'ترتيب: ${state.sortField.label}',
                    style: const TextStyle(fontSize: 11.5),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                    side: const BorderSide(color: AppColors.border),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
              // عدّاد النتائج في سطر الفلترة نفسه: لا سطر إضافي يستهلك ارتفاعاً
              // The result count lives on the filter line itself: no extra row eating height.
              if (!state.isLoading && state.error == null) ...[
                const SizedBox(width: 8),
                Text(
                  '${state.total} فاتورة',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
          // شرائح الفلاتر النشطة: كل فلتر يُزال وحده، و«مسح الكل» يعيد القائمة كاملة
          // Active-filter chips: each filter is removed alone, "clear all" restores the full list.
          if (state.hasActiveFilters) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _activeFilterChips(state, reference),
            ),
          ],
        ],
      ),
    );
  }

  /// نص النطاق الزمني لشريحة الفلتر النشطة
  /// The date-range text for the active filter chip.
  String _rangeText(CuttingBillsListState state) {
    final from = state.fromDate;
    final to = state.toDate;
    return switch ((from, to)) {
      (final DateTime a, final DateTime b) => '${_fmt(a)} — ${_fmt(b)}',
      (final DateTime a, null) => 'من ${_fmt(a)}',
      (null, final DateTime b) => 'إلى ${_fmt(b)}',
      _ => '',
    };
  }

  String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  /// لوحة الفلترة الموسّعة — تعيد صورة كاملة لكل الفلاتر فتُطبّق دفعة واحدة
  /// The extended filter sheet — returns a whole picture of every filter, applied at once.
  Future<void> _openFilterSheet() async {
    final state = _listState;
    final result = await showModalBottomSheet<BillsFilterResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => BillsFilterSheet(state: state, editMode: _isEditPicker),
    );

    if (result == null || !mounted) return;
    await _listNotifier.applyFilters(
      from: result.from,
      to: result.to,
      billKind: result.billKind,
      delivery: result.delivery,
      stage: result.stage,
      payment: result.payment,
      urgent: result.urgent,
      branch: result.branch,
      year: result.year,
    );
  }

  /// لوحة الفرز — الحقل والاتجاه معاً
  /// The sort sheet — the field and the direction together.
  Future<void> _openSortSheet() async {
    final state = _listState;
    final result = await showModalBottomSheet<BillsSortResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder:
          (_) => BillsSortSheet(
            current: state.sortField,
            desc: state.sortDesc,
            editMode: _isEditPicker,
          ),
    );

    if (result == null || !mounted) return;
    await ref
        .read(cuttingBillsListProvider.notifier)
        .setSortDirection(result.field, result.desc);
  }

  /// شرائح الفلاتر النشطة — تسمية عربية لكل فلتر مع إمكانية إزالته وحده.
  /// أسماء المراحل من قاموس ORDSTATE نفسه الذي يغذي لوحة الفلترة.
  /// The active-filter chips — an Arabic label per filter, removable on its own.
  /// Stage names come from the same ORDSTATE dictionary feeding the filter sheet.
  List<Widget> _activeFilterChips(
    CuttingBillsListState state,
    TailoringReference? reference,
  ) {
    final notifier = _listNotifier;
    final chips = <Widget>[];

    void add(String label, String key) {
      chips.add(
        InputChip(
          label: Text(label, style: const TextStyle(fontSize: 11)),
          labelStyle: TextStyle(
            color: AppColors.primary,
            fontWeight: FontWeight.w700,
          ),
          deleteIcon: const Icon(Icons.close_rounded, size: 14),
          onDeleted: () => notifier.removeFilter(key),
          backgroundColor: AppColors.primary.withValues(alpha: 0.08),
          side: BorderSide(color: AppColors.primary.withValues(alpha: 0.35)),
          visualDensity: VisualDensity.compact,
        ),
      );
    }

    if (state.hasRange) add(_rangeText(state), 'date');
    if (state.billKind != null) {
      // الشريحة باسم النوع لا بكوده — نفس خريطة بطاقة الفاتورة ولوحة الفلترة
      // The chip carries the kind name, not its code — the same map as the card and sheet.
      add(
        cuttingBillKindName(state.billKind) ?? 'نوع ${state.billKind}',
        'billKind',
      );
    }
    if (state.delivery != null) {
      add(
        CuttingDeliveryFilter.fromKey(state.delivery)?.label ?? state.delivery!,
        'delivery',
      );
    }
    if (state.stage != null) {
      final name =
          reference?.activeStages
              .where((s) => s.ordsid == state.stage)
              .firstOrNull
              ?.ordsname;
      add(name ?? 'مرحلة ${state.stage}', 'stage');
    }
    if (state.payment != null) {
      add(
        CuttingPaymentStatus.fromKey(state.payment)?.label ?? state.payment!,
        'payment',
      );
    }
    if (state.urgent != null) {
      add(state.urgent! ? 'مستعجلة' : 'غير مستعجلة', 'urgent');
    }
    if (state.branch != null) add('فرع ${state.branch}', 'branch');
    if (state.year != null) add('سنة ${state.year}', 'year');

    chips.add(
      ActionChip(
        label: const Text('مسح الكل', style: TextStyle(fontSize: 11)),
        onPressed: () => notifier.clearFilters(),
        backgroundColor: AppColors.surfaceSubtle,
        side: const BorderSide(color: AppColors.border),
        visualDensity: VisualDensity.compact,
      ),
    );
    return chips;
  }

  Widget _buildContent(CuttingBillsListState state) {
    if (state.isLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 14),
            Text(
              'جارٍ تحميل فواتير التفصيل...',
              style: TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
          ],
        ),
      );
    }

    // الخطأ يُعرض فقط عندما لا توجد صفوف: خطأ عابر أثناء تحديث قائمة ظاهرة لا يغطّيها
    // The error shows only when there are no rows: a transient error while a visible list is
    // refreshing must not cover it.
    if (state.error != null && state.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.wifi_off_rounded,
                size: 52,
                color: AppColors.error,
              ),
              const SizedBox(height: 14),
              Text(
                state.error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => _listNotifier.refresh(),
                icon: const Icon(Icons.refresh_rounded),
                label: Text('إعادة المحاولة'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (state.isEmpty) return _buildEmptyState(state);

    return RefreshIndicator(
      onRefresh: () => _listNotifier.refresh(),
      child: ListView.separated(
        controller: _scrollCtrl,
        // بطاقات مفصولة بمساحة: القائمة تتنفّس كما في قائمة عملاء المقاسات
        // Cards separated by spacing: the list breathes exactly like the measurements customers list.
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
        itemCount: state.items.length + (state.hasMore ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (_, index) {
          if (index >= state.items.length) return _buildLoadMoreRow(state);
          final bill = state.items[index];
          final canEdit = ref.watch(
            authNotifierProvider.select((a) => a.can(Perm.tailoringUpdate)),
          );
          return BillListTile(
            bill: bill,
            onTap: () => _openBill(bill),
            onEdit:
                (widget.mode == CuttingBillsListMode.view && canEdit)
                    ? () => _openEditBill(bill)
                    : null,
          );
        },
      ),
    );
  }

  Widget _buildLoadMoreRow(CuttingBillsListState state) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Center(
        child:
            state.isLoadingMore
                ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                : TextButton(
                  onPressed: () => _listNotifier.loadMore(),
                  child: Text('تحميل المزيد', style: TextStyle(fontSize: 12)),
                ),
      ),
    );
  }

  /// حالة فراغ تفسيرية: البحث أو الفلتر أو حدود الـ VIEW — كل حالة بنصّها
  /// An explanatory empty state: search, filter or the view's scope — each with its own text.
  Widget _buildEmptyState(CuttingBillsListState state) {
    final (icon, title, description) = switch (state) {
      final s when s.query.isNotEmpty => (
        Icons.search_off_rounded,
        'لا نتائج للبحث',
        'لم تُطابق «${s.query}» أي فاتورة. جرّب رقم الفاتورة أو اسم العميل أو رقم الهاتف.',
      ),
      final s when s.hasActiveFilters => (
        Icons.filter_alt_off_rounded,
        'لا فواتير مطابقة للفلاتر',
        'لا توجد فواتير تطابق الفلاتر المحددة. وسّع النطاق أو امسح بعض الفلاتر.',
      ),
      _ => (
        Icons.content_cut_rounded,
        'لا توجد فواتير تفصيل',
        _isEditPicker
            ? 'لا توجد فواتير تفصيل متاحة للتعديل في الجداول الأساسية.'
            : 'تُعرض في هذا القسم الفواتير المُسندة إلى قصّاص وخيّاط فقط. الفواتير غير المسندة '
                'لا تظهر هنا، وهذا حدّ في مصدر البيانات لا خطأ في التطبيق.',
      ),
    };

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: AppColors.textMuted),
            const SizedBox(height: 14),
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              description,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
            if (state.query.isNotEmpty || state.hasActiveFilters) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () {
                  _searchCtrl.clear();
                  _listNotifier.clearFilters();
                },
                icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
                label: Text('مسح البحث والفلتر'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.border),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _openEditBill(CuttingBillSummary bill) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CuttingBillEditScreen(billKey: bill.key),
      ),
    );
  }

  /// فتح الفاتورة حسب وضع القائمة
  /// Open the bill according to the list's mode.
  void _openBill(CuttingBillSummary bill) {
    switch (widget.mode) {
      case CuttingBillsListMode.view:
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => CuttingBillViewScreen(billKey: bill.key),
          ),
        );
      case CuttingBillsListMode.editPicker:
        // تُعاد الفاتورة إلى لوحة التفصيل التي تفتح نموذج التعديل المشترك.
        // The dashboard receives the bill and opens the shared edit form.
        Navigator.of(context).pop(bill);
      case CuttingBillsListMode.progressPicker:
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => CuttingBillProgressScreen(billKey: bill.key),
          ),
        );
    }
  }
}
