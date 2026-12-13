import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/app_notification_model.dart';
import '../providers/notifications_provider.dart';

/// زر الإشعارات في شريط التطبيق، مع شارة بعدد الإشعارات الجديدة.
class NotificationBellButton extends ConsumerWidget {
  const NotificationBellButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inbox = ref.watch(notificationsProvider);
    final items = inbox.asData?.value ?? const <AppNotificationModel>[];
    final unreadCount = items.where((item) => item.deliveredAt == null).length;

    return IconButton(
      tooltip: unreadCount == 0 ? 'الإشعارات' : '$unreadCount إشعار جديد',
      onPressed: () => showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (_) => const NotificationCenterDialog(),
      ),
      icon: SizedBox(
        width: 36,
        height: 36,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Icon(
              unreadCount == 0
                  ? Icons.notifications_none_rounded
                  : Icons.notifications_active_rounded,
              color: unreadCount == 0 ? AppColors.textSecondary : AppColors.primary,
              size: 25,
            ),
            if (unreadCount > 0)
              Positioned(
                top: -3,
                right: -5,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: AppColors.error,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    unreadCount > 99 ? '99+' : '$unreadCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// النافذة المنبثقة التي تعرض كل إشعارات المستخدم، الأحدث أولاً.
class NotificationCenterDialog extends ConsumerStatefulWidget {
  const NotificationCenterDialog({super.key});

  @override
  ConsumerState<NotificationCenterDialog> createState() =>
      _NotificationCenterDialogState();
}

class _NotificationCenterDialogState
    extends ConsumerState<NotificationCenterDialog> {
  bool _showSearch = false;
  String _searchQuery = '';
  bool _markedOnOpen = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_markAllReadOnOpen);
  }

  Future<void> _markAllReadOnOpen() async {
    if (_markedOnOpen) return;
    _markedOnOpen = true;
    final items =
        ref.read(notificationsProvider).asData?.value ??
        const <AppNotificationModel>[];
    final unread = items
        .where((item) => item.deliveredAt == null && item.archiveId > 0)
        .toList();
    if (unread.isEmpty) return;
    final repo = ref.read(notificationRepositoryProvider);
    for (final item in unread) {
      try {
        await repo.acknowledge(item.archiveId);
      } catch (_) {}
    }
    if (mounted) {
      ref.invalidate(notificationsProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inbox = ref.watch(notificationsProvider);
    final size = MediaQuery.sizeOf(context);
    final availableHeight = size.height - 48;
    final dialogHeight = availableHeight < 560 ? availableHeight : 560.0;
    final dialogWidth = size.width < 600 ? size.width - 28 : 520.0;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
      backgroundColor: Colors.transparent,
      child: SizedBox(
        width: dialogWidth,
        height: dialogHeight,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.16),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            children: [
              _DialogHeader(
                unreadCount: inbox.asData?.value
                        .where((item) => item.deliveredAt == null)
                        .length ??
                    0,
                showSearch: _showSearch,
                onToggleSearch: () => setState(() {
                  _showSearch = !_showSearch;
                  if (!_showSearch) _searchQuery = '';
                }),
                onRefresh: () => ref.invalidate(notificationsProvider),
                onClose: () => Navigator.of(context).pop(),
              ),
              if (_showSearch)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
                  child: TextField(
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: 'بحث في الإشعارات...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () =>
                                  setState(() => _searchQuery = ''),
                            )
                          : null,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _searchQuery = v.trim()),
                  ),
                ),
              Expanded(
                child: inbox.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (_, __) => _DialogMessage(
                    icon: Icons.cloud_off_rounded,
                    title: 'تعذّر تحميل الإشعارات',
                    message: 'تحقق من اتصال الخادم ثم أعد المحاولة.',
                    action: TextButton.icon(
                      onPressed: () => ref.invalidate(notificationsProvider),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('إعادة المحاولة'),
                    ),
                  ),
                  data: (sourceItems) {
                    if (sourceItems.isEmpty) {
                      return const _DialogMessage(
                        icon: Icons.notifications_none_rounded,
                        title: 'لا توجد إشعارات',
                        message: 'ستظهر الإشعارات الجديدة هنا بعد وصولها.',
                      );
                    }
                    final q = _searchQuery.toLowerCase();
                    final items = sourceItems
                        .where(
                          (item) =>
                              q.isEmpty ||
                              item.title.toLowerCase().contains(q) ||
                              item.body.toLowerCase().contains(q),
                        )
                        .toList()
                      ..sort(_compareNewestFirst);
                    if (items.isEmpty) {
                      return const _DialogMessage(
                        icon: Icons.search_off_rounded,
                        title: 'لا توجد نتائج',
                        message: 'جرّب البحث بكلمات أخرى.',
                      );
                    }
                    return RefreshIndicator(
                      onRefresh: () => ref
                          .refresh(notificationsProvider.future)
                          .then<void>((_) {}),
                      child: ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) => _NotificationRow(
                          item: items[index],
                          onTap: () => _openDetails(items[index]),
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

  Future<void> _openDetails(AppNotificationModel item) async {
    final navigator = Navigator.of(context, rootNavigator: true);

    if (item.deliveredAt == null && item.archiveId > 0) {
      try {
        await ref.read(notificationRepositoryProvider).acknowledge(item.archiveId);
        ref.invalidate(notificationsProvider);
      } catch (_) {
        // إبقاء التفاصيل متاحة حتى لو تعذر تسجيل القراءة مؤقتاً.
      }
    }

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => NotificationDetailsDialog(item: item),
    );
  }

  static int _compareNewestFirst(
    AppNotificationModel left,
    AppNotificationModel right,
  ) {
    final leftDate = DateTime.tryParse(
      (left.createdOn ?? '').replaceFirst(' ', 'T'),
    );
    final rightDate = DateTime.tryParse(
      (right.createdOn ?? '').replaceFirst(' ', 'T'),
    );
    if (leftDate != null && rightDate != null) {
      final byDate = rightDate.compareTo(leftDate);
      if (byDate != 0) return byDate;
    } else if (leftDate != null) {
      return -1;
    } else if (rightDate != null) {
      return 1;
    }
    return right.archiveId.compareTo(left.archiveId);
  }
}

class _DialogHeader extends StatelessWidget {
  const _DialogHeader({
    required this.unreadCount,
    required this.showSearch,
    required this.onToggleSearch,
    required this.onRefresh,
    required this.onClose,
  });

  final int unreadCount;
  final bool showSearch;
  final VoidCallback onToggleSearch;
  final VoidCallback onRefresh;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 10, 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        border: const Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(Icons.notifications_active_outlined,
                color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'إشعاراتي',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  unreadCount == 0
                      ? 'جميع الإشعارات مقروءة'
                      : '$unreadCount إشعار جديد',
                  style: TextStyle(
                    color: unreadCount == 0
                        ? AppColors.textMuted
                        : AppColors.primary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'بحث',
            icon: Icon(
              showSearch ? Icons.search_off : Icons.search,
              color: showSearch ? AppColors.primary : AppColors.textSecondary,
            ),
            onPressed: onToggleSearch,
          ),
          IconButton(
            tooltip: 'تحديث',
            icon: Icon(Icons.refresh, color: AppColors.textSecondary),
            onPressed: onRefresh,
          ),
          IconButton(
            onPressed: onClose,
            tooltip: 'إغلاق',
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({required this.item, required this.onTap});

  final AppNotificationModel item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isNew = item.deliveredAt == null;
    return Material(
      color: isNew ? AppColors.surface : AppColors.surface.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: isNew
                  ? AppColors.primary.withValues(alpha: 0.22)
                  : AppColors.border,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isNew
                      ? AppColors.primary.withValues(alpha: 0.09)
                      : AppColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _eventIcon(item.eventType),
                  color: isNew ? AppColors.primary : AppColors.textMuted,
                  size: 20,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13,
                        fontWeight: isNew ? FontWeight.bold : FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.body.isEmpty ? _eventLabel(item.eventType) : item.body,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _formatDate(item.createdOn),
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (isNew)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'جديد',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                )
              else
                Icon(Icons.chevron_left_rounded,
                    color: AppColors.textMuted, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class NotificationDetailsDialog extends StatelessWidget {
  const NotificationDetailsDialog({super.key, required this.item});

  final AppNotificationModel item;

  @override
  Widget build(BuildContext context) {
    final isNew = item.deliveredAt == null;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.09),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      _eventIcon(item.eventType),
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'تفاصيل الإشعار',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'إغلاق',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                item.title,
                style: TextStyle(
                  color: AppColors.primaryDark,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  height: 1.5,
                ),
              ),
              if (item.body.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  item.body,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                    height: 1.7,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _DetailLine(
                      label: 'النوع',
                      value: _eventLabel(item.eventType),
                    ),
                    const SizedBox(height: 8),
                    _DetailLine(
                      label: 'التاريخ',
                      value: _formatDate(item.createdOn),
                    ),
                    if (item.refType != null || item.refId != null) ...[
                      const SizedBox(height: 8),
                      _DetailLine(
                        label: 'المرجع',
                        value: '${item.refType ?? '—'}'
                            '${item.refId == null ? '' : ' #${item.refId}'}',
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  isNew ? 'تم تمييزه كمقروء عند فتح التفاصيل' : 'مقروء',
                  style: TextStyle(
                    color: isNew ? AppColors.primary : AppColors.textMuted,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 64,
          child: Text(
            label,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _DialogMessage extends StatelessWidget {
  const _DialogMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 42, color: AppColors.primary),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                height: 1.5,
              ),
            ),
            if (action != null) ...[
              const SizedBox(height: 12),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

IconData _eventIcon(String eventType) {
  final type = eventType.toUpperCase();
  if (type.contains('INVOICE')) return Icons.receipt_long_outlined;
  if (type.contains('ENTRY')) return Icons.account_balance_outlined;
  if (type.contains('VOUCHER') || type.contains('RECEIVE') || type.contains('SARF')) {
    return Icons.payments_outlined;
  }
  return Icons.notifications_outlined;
}

String _eventLabel(String eventType) {
  switch (eventType.toUpperCase()) {
    case 'INVOICE_CREATED':
      return 'فاتورة جديدة';
    case 'INVOICE_UPDATED':
      return 'تعديل فاتورة';
    case 'ENTRY_CREATED':
      return 'قيد جديد';
    case 'VOUCHER_CREATED':
      return 'سند جديد';
    case 'GENERIC':
      return 'تنبيه عام';
    default:
      return eventType;
  }
}

String _formatDate(String? value) {
  if (value == null || value.trim().isEmpty) return 'وقت غير محدد';
  final parsed = DateTime.tryParse(value.trim().replaceFirst(' ', 'T'));
  if (parsed == null) return value;
  final dateTime = parsed.toLocal();
  final date = '${dateTime.year.toString().padLeft(4, '0')}/'
      '${dateTime.month.toString().padLeft(2, '0')}/'
      '${dateTime.day.toString().padLeft(2, '0')}';
  final time = '${dateTime.hour.toString().padLeft(2, '0')}:'
      '${dateTime.minute.toString().padLeft(2, '0')}';
  return '$date  •  $time';
}
