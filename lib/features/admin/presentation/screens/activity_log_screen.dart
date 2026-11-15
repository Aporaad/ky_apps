import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../providers/activity_log_provider.dart';
import '../widgets/activity_filter_sheet.dart';
import '../widgets/activity_tile.dart';

/// شاشة سجل النشاط العام — بحث + فلترة متقدمة بكل المتغيّرات على مستوى الخادم
/// The general audit-trail screen: search and advanced filtering over every variable, server-side.
///
/// كانت البطاقة تُفتح على منتقي مستخدم أولاً لأن الخادم لم يكن يقدّم سجلاً عاماً؛ صار `/activity`
/// موجوداً، فتُفتح الشاشة الآن على كل السجل ويُستخدم المستخدم أحد الفلاتر لا شرطاً مسبقاً.
/// The card used to open a user picker first because there was no general endpoint. Now that
/// `/activity` exists, the screen opens on the whole log and "user" is just one filter among many.
class ActivityLogScreen extends ConsumerStatefulWidget {
  /// فتح السجل مثبَّتًا على مستخدم بعينه (من بطاقة مستخدم) — فارغ للسجل العام
  /// Open pinned to one user (from a user card); empty for the general log.
  final int? initialUserId;

  /// اسم المستخدم للعرض في العنوان عند الفتح من بطاقة مستخدم
  /// Display name shown in the title when opened from a user's card.
  final String? userName;

  const ActivityLogScreen({this.initialUserId, this.userName, super.key});

  @override
  ConsumerState<ActivityLogScreen> createState() => _ActivityLogScreenState();
}

class _ActivityLogScreenState extends ConsumerState<ActivityLogScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    // فتح نظيف دائماً: المزود غير autoDispose ويعيش بين الزيارات، فلو تُركت فلاتر زيارة
    // سابقة لتسرّب فلتر مستخدم بطاقة سابقة إلى السجل العام.
    // Always a clean open: the provider is not autoDispose and lives across visits, so stale
    // filters from a prior user card would otherwise leak into the general trail.
    Future.microtask(() {
      ref.read(activityLogProvider.notifier).openFresh(
        userId: widget.initialUserId?.toString(),
      );
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openFilters() async {
    final state = ref.read(activityLogProvider);
    final chosen = await showActivityFilterSheet(
      context,
      initial: state.filters,
      options: state.options,
    );
    if (chosen == null || !mounted) return;

    ref.read(activityLogProvider.notifier).applyFilters(chosen);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(activityLogProvider);
    final notifier = ref.read(activityLogProvider.notifier);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('سجل النشاط'),
            if (widget.userName != null)
              Text(
                widget.userName!,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.normal,
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'تحديث',
            onPressed: state.isLoading ? null : notifier.load,
          ),
          const _DisabledExportButton(),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(112),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        textInputAction: TextInputAction.search,
                        onChanged: notifier.search,
                        decoration: InputDecoration(
                          hintText: 'ابحث في الوصف أو الكود أو الكيان…',
                          isDense: true,
                          prefixIcon: const Icon(Icons.search_rounded, size: 20),
                          suffixIcon: state.search.isEmpty
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 18),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    notifier.search('');
                                  },
                                ),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: AppColors.border),
                          ),
                          contentPadding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _FilterButton(
                      count: state.activeFilterCount,
                      onPressed: _openFilters,
                    ),
                  ],
                ),
              ),
              _StatusBar(state: state, notifier: notifier),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (state.filters.activeCount > 0 || state.search.isNotEmpty)
              _ActiveFilterSummary(state: state, notifier: notifier),
            if (!state.isLoading || state.rows.isNotEmpty)
              _Totals(state: state),
            Expanded(child: _Trail(state: state, notifier: notifier)),
          ],
        ),
      ),
    );
  }
}

/// شريط الحالة السريع فوق القائمة
/// The quick status strip above the list.
class _StatusBar extends StatelessWidget {
  final ActivityLogState state;
  final ActivityLogNotifier notifier;

  const _StatusBar({required this.state, required this.notifier});

  @override
  Widget build(BuildContext context) {
    const options = <MapEntry<String?, String>>[
      MapEntry(null, 'الكل'),
      MapEntry('success', 'ناجحة'),
      MapEntry('failed', 'فاشلة'),
    ];
    final current = state.filters.status;

    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        itemCount: options.length + state.options.entityTypes.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          if (index < options.length) {
            final entry = options[index];
            final selected = entry.key == current;

            return ChoiceChip(
              label: Text(entry.value),
              selected: selected,
              onSelected: (_) => notifier.setStatus(entry.key),
              showCheckmark: false,
              selectedColor: AppColors.primary.withValues(alpha: 0.14),
              labelStyle: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                color: selected ? AppColors.primary : AppColors.textSecondary,
              ),
            );
          }

          // فلاتر الكيان السريعة — المتبقّية من ورقة الفلترة تظهر هنا للاختصار
          // Quick entity filters — the ones surfaced from the sheet for one-tap access.
          final entity = state.options.entityTypes[index - options.length];
          final selectedEntity = state.filters.entityType == entity;

          return ChoiceChip(
            label: Text(entity),
            selected: selectedEntity,
            onSelected: (on) => notifier.applyFilters(
              on
                  ? state.filters.copyWith(entityType: entity)
                  : state.filters.copyWith(clearEntityType: true),
            ),
            showCheckmark: false,
            selectedColor: AppColors.accent.withValues(alpha: 0.16),
            labelStyle: TextStyle(
              fontSize: 12,
              color: selectedEntity ? AppColors.accent : AppColors.textSecondary,
            ),
          );
        },
      ),
    );
  }
}

/// شرائط الفلاتر الفعّالة القابلة للإزالة
/// Removable chips for the filters currently on.
class _ActiveFilterSummary extends StatelessWidget {
  final ActivityLogState state;
  final ActivityLogNotifier notifier;

  const _ActiveFilterSummary({required this.state, required this.notifier});

  @override
  Widget build(BuildContext context) {
    final f = state.filters;
    final chips = <Widget>[];

    void add(String label, VoidCallback onRemove) {
      chips.add(
        InputChip(
          label: Text(label),
          onDeleted: onRemove,
          deleteIcon: const Icon(Icons.close_rounded, size: 16),
          labelStyle: TextStyle(fontSize: 11.5, color: AppColors.primary),
          backgroundColor: AppColors.primary.withValues(alpha: 0.08),
          side: BorderSide(color: AppColors.primary.withValues(alpha: 0.3)),
        ),
      );
    }

    if (f.hasUser) {
      add(
        f.user == 'me' ? 'جلستي' : 'المستخدم ${f.user}',
        () => notifier.setUser(null),
      );
    }
    if (f.status != null) {
      add(f.status == 'success' ? 'ناجحة' : 'فاشلة', () => notifier.setStatus(null));
    }
    if (f.module != null) {
      add(
        'القسم: ${permModuleLabels[f.module] ?? f.module}',
        () => notifier.applyFilters(f.copyWith(clearModule: true)),
      );
    }
    if (f.action != null) {
      add('العملية: ${f.action}', () => notifier.applyFilters(f.copyWith(clearAction: true)));
    }
    if (f.entityType != null) {
      add('الكيان: ${f.entityType}', () => notifier.applyFilters(f.copyWith(clearEntityType: true)));
    }
    if (f.platform != null) {
      add('المنصّة: ${f.platform}', () => notifier.applyFilters(f.copyWith(clearPlatform: true)));
    }
    if (f.ip != null) {
      add('IP: ${f.ip}', () => notifier.applyFilters(f.copyWith(clearIp: true)));
    }
    if (f.fromDate != null || f.toDate != null) {
      final range = '${f.fromDate ?? '…'} ← ${f.toDate ?? '…'}';
      add(range, () => notifier.applyFilters(f.copyWith(clearDates: true)));
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ...chips,
          TextButton.icon(
            onPressed: notifier.clearFilters,
            icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
            label: const Text('مسح الكل', style: TextStyle(fontSize: 12)),
            style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// سطر العدّاد — كم سطراً محمّل من الإجمالي بعد الفلترة
/// The counter line: rows loaded out of the filtered total.
class _Totals extends StatelessWidget {
  final ActivityLogState state;

  const _Totals({required this.state});

  @override
  Widget build(BuildContext context) {
    if (state.isLoading && state.rows.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'عرض ${state.rows.length} من ${state.total} عملية',
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          ),
          if (state.activeFilterCount > 0)
            const Text(
              'فلترة الخادم',
              style: TextStyle(fontSize: 11, color: AppColors.info),
            ),
        ],
      ),
    );
  }
}

/// جسم القائمة بالحالات الأربع
/// The list body with its four states.
class _Trail extends StatelessWidget {
  final ActivityLogState state;
  final ActivityLogNotifier notifier;

  const _Trail({required this.state, required this.notifier});

  @override
  Widget build(BuildContext context) {
    if (state.isLoading && state.rows.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.error != null && state.rows.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline_rounded, size: 40, color: AppColors.error),
              const SizedBox(height: 10),
              Text(
                state.error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, height: 1.5),
              ),
              const SizedBox(height: 12),
              FilledButton.tonal(onPressed: notifier.load, child: const Text('إعادة المحاولة')),
            ],
          ),
        ),
      );
    }

    if (state.rows.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 70),
          Icon(Icons.filter_alt_off_rounded, size: 42, color: AppColors.textMuted),
          const SizedBox(height: 10),
          const Text(
            'لا عمليات مطابقة',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              state.activeFilterCount > 0 || state.search.isNotEmpty
                  ? 'جرّب توسيع الفلاتر أو مسح البحث.'
                  : 'لا يُكتب في السجل إلا ما مرّ عبر الـ API.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, height: 1.5),
            ),
          ),
        ],
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
      itemCount: state.rows.length + (state.hasMore ? 1 : 0),
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        if (index >= state.rows.length) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: state.isLoadingMore
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : OutlinedButton.icon(
                      onPressed: notifier.loadMore,
                      icon: const Icon(Icons.expand_more_rounded, size: 18),
                      label: const Text('تحميل المزيد'),
                    ),
            ),
          );
        }

        // السجل العام يُظهر الفاعل لأن كل سطر قد يكون من مستخدم مختلف
        // The general trail shows the actor, since each row may belong to a different user.
        return ActivityTile(row: state.rows[index], showActor: true);
      },
    );
  }
}

/// زر الفلترة مع عدّ الفلاتر الفعّالة
/// The filter button, badged with the active-filter count.
class _FilterButton extends StatelessWidget {
  final int count;
  final VoidCallback onPressed;

  const _FilterButton({required this.count, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 48,
      height: 44,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              padding: EdgeInsets.zero,
              side: BorderSide(
                color: count > 0 ? AppColors.primary : AppColors.border,
              ),
              foregroundColor: count > 0 ? AppColors.primary : AppColors.textSecondary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Icon(Icons.tune_rounded, size: 22),
          ),
          if (count > 0)
            Positioned(
              top: -6,
              right: -6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                constraints: const BoxConstraints(minWidth: 18),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// زر التصدير/الطباعة مطفأ عمداً — خارج النطاق بقرار صريح ولا يُيوهم المستخدم أنه يعمل
/// The export/print button, deliberately disabled: out of scope and must not pretend to work.
class _DisabledExportButton extends StatelessWidget {
  const _DisabledExportButton();

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.print_outlined, color: AppColors.textMuted),
      tooltip: 'الطباعة والتصدير غير مطبَّقَين بعد',
      onPressed: null,
    );
  }
}

