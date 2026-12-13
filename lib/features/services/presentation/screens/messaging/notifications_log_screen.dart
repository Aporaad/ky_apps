import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/constants/permission_codes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/widgets/permission_gate.dart';
import '../../../../auth/presentation/providers/auth_notifier.dart';
import '../../../data/models/service_notification_model.dart';
import '../../../providers/notification_admin_provider.dart';
import '../../widgets/notification_config_dialog.dart';
import 'notification_compose_screen.dart';

class NotificationsLogScreen extends ConsumerStatefulWidget {
  const NotificationsLogScreen({super.key});

  @override
  ConsumerState<NotificationsLogScreen> createState() =>
      _NotificationsLogScreenState();
}

class _NotificationsLogScreenState extends ConsumerState<NotificationsLogScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  static const _tabs = <String>['all', 'sent', 'pending', 'failed'];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: _tabs.length, vsync: this);
    _tabCtrl.addListener(() {
      if (!_tabCtrl.indexIsChanging) {
        ref
            .read(notificationAdminProvider.notifier)
            .setTab(_tabs[_tabCtrl.index]);
      }
    });
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels >=
        _scrollCtrl.position.maxScrollExtent - 200) {
      ref.read(notificationAdminProvider.notifier).loadMore();
    }
  }

  Future<void> _openConfig() async {
    await showDialog<bool>(
      context: context,
      builder: (_) => const NotificationConfigDialog(),
    );
  }

  Future<void> _openCompose({ServiceNotificationModel? editing}) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => NotificationComposeScreen(editing: editing),
    );
    if (changed == true && mounted) {
      ref.read(notificationAdminProvider.notifier).load(refresh: true);
    }
  }

  Future<void> _runAction(int id, String actionName) async {
    final res = await ref
        .read(notificationAdminRepositoryProvider)
        .action(id, actionName);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message ?? (res.success ? 'تم التنفيذ' : 'فشل')),
        backgroundColor: res.success ? null : Colors.red,
      ),
    );
    if (res.success) {
      ref.read(notificationAdminProvider.notifier).load(refresh: true);
    }
  }

  Future<void> _deleteItem(int id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تأكيد الحذف'),
        content: const Text('هل تريد حذف هذا الإشعار نهائياً؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final res = await ref
        .read(notificationAdminRepositoryProvider)
        .deleteNotification(id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(res.message ?? 'تم الحذف')),
    );
    if (res.success) {
      ref.read(notificationAdminProvider.notifier).load(refresh: true);
    }
  }

  Future<void> _runBulk(String actionName) async {
    final ids = ref.read(notificationAdminProvider).selectedIds.toList();
    if (ids.isEmpty) return;
    final res = await ref
        .read(notificationAdminRepositoryProvider)
        .bulkAction(actionName, ids);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(res.message ?? 'تم التنفيذ')),
    );
    if (res.success) {
      ref.read(notificationAdminProvider.notifier).clearSelection();
      ref.read(notificationAdminProvider.notifier).load(refresh: true);
    }
  }

  void _showFilterSheet() {
    final state = ref.read(notificationAdminProvider);
    String eventType = state.eventType;
    String sortBy = state.sortBy;
    String sortDir = state.sortDir;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'تصفية وفرز الإشعارات',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: eventType,
                decoration: const InputDecoration(
                  labelText: 'نوع الحدث',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: '', child: Text('الكل')),
                  DropdownMenuItem(value: 'GENERIC', child: Text('عام')),
                  DropdownMenuItem(
                    value: 'INVOICE_CREATED',
                    child: Text('إنشاء فاتورة'),
                  ),
                  DropdownMenuItem(
                    value: 'INVOICE_UPDATED',
                    child: Text('تحديث فاتورة'),
                  ),
                  DropdownMenuItem(
                    value: 'ENTRY_CREATED',
                    child: Text('إنشاء قيد'),
                  ),
                  DropdownMenuItem(
                    value: 'VOUCHER_CREATED',
                    child: Text('إنشاء سند'),
                  ),
                ],
                onChanged: (v) => setSheetState(() => eventType = v ?? ''),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: sortBy,
                decoration: const InputDecoration(
                  labelText: 'الفرز حسب',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'created_on',
                    child: Text('تاريخ الإنشاء'),
                  ),
                  DropdownMenuItem(
                    value: 'notif_id',
                    child: Text('رقم الإشعار'),
                  ),
                  DropdownMenuItem(value: 'status', child: Text('الحالة')),
                ],
                onChanged: (v) =>
                    setSheetState(() => sortBy = v ?? 'created_on'),
              ),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'desc', label: Text('الأحدث أولاً')),
                  ButtonSegment(value: 'asc', label: Text('الأقدم أولاً')),
                ],
                selected: {sortDir},
                onSelectionChanged: (s) =>
                    setSheetState(() => sortDir = s.first),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  ref
                      .read(notificationAdminProvider.notifier)
                      .setFilters(
                        eventType: eventType,
                        sortBy: sortBy,
                        sortDir: sortDir,
                      );
                },
                child: const Text('تطبيق'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showDetails(ServiceNotificationModel item) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تفاصيل الإشعار #${item.notifId}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _detailRow('العنوان', item.title),
              _detailRow('النص', item.body),
              _detailRow('الحالة', item.status),
              _detailRow('نوع الحدث', item.eventType),
              _detailRow(
                'المستخدم المستهدف',
                item.targetUserName.isNotEmpty
                    ? '${item.targetUserName} (#${item.targetUserId})'
                    : '${item.targetUserId ?? '-'}',
              ),
              if (item.targetAccNo != null)
                _detailRow('رقم الحساب', item.targetAccNo!),
              if (item.refType != null)
                _detailRow('المرجع', '${item.refType} #${item.refId ?? ''}'),
              _detailRow('المحاولات', item.attempts.toString()),
              if (item.lastError != null)
                _detailRow('آخر خطأ', item.lastError!),
              if (item.createdOn != null)
                _detailRow('تاريخ الإنشاء', item.createdOn!),
              if (item.sentAt != null) _detailRow('تاريخ الإرسال', item.sentAt!),
              if (item.fcmMsgId != null) _detailRow('FCM ID', item.fcmMsgId!),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 2),
          Text(value, softWrap: true),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationAdminProvider);
    final auth = ref.watch(authNotifierProvider);
    final canToggle = auth.can(Perm.notificationsToggle);
    final canUpdate = auth.can(Perm.notificationsUpdate);
    final canDelete = auth.can(Perm.notificationsDelete);

    return Scaffold(
      appBar: AppBar(
        title: const Text('الإشعارات'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref
                .read(notificationAdminProvider.notifier)
                .load(refresh: true),
          ),
          IconButton(
            tooltip: 'تحديد متعدد',
            icon: Icon(
              state.selectionMode
                  ? Icons.check_box
                  : Icons.check_box_outline_blank,
            ),
            onPressed: () => ref
                .read(notificationAdminProvider.notifier)
                .toggleSelectionMode(),
          ),
          PermissionGate(
            code: Perm.notificationsSettingsManage,
            child: IconButton(
              tooltip: 'إعدادات الإشعارات',
              icon: const Icon(Icons.settings_outlined),
              onPressed: _openConfig,
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          tabs: const [
            Tab(text: 'الكل'),
            Tab(text: 'المرسلة'),
            Tab(text: 'المنتظرة'),
            Tab(text: 'الفاشلة'),
          ],
        ),
      ),
      floatingActionButton: PermissionGate(
        code: Perm.notificationsCreate,
        child: FloatingActionButton.extended(
          onPressed: () => _openCompose(),
          icon: const Icon(Icons.add_alert_outlined),
          label: const Text('إرسال إشعار'),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      hintText: 'بحث في العنوان، النص، المستخدم...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: state.search.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchCtrl.clear();
                                ref
                                    .read(notificationAdminProvider.notifier)
                                    .setSearch('');
                              },
                            )
                          : null,
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (v) => ref
                        .read(notificationAdminProvider.notifier)
                        .setSearch(v),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  tooltip: 'تصفية وفرز',
                  onPressed: _showFilterSheet,
                  icon: const Icon(Icons.tune),
                ),
              ],
            ),
          ),
          if (state.selectionMode)
            Container(
              color: AppColors.primary.withValues(alpha: 0.08),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('المحدد: ${state.selectedIds.length}'),
                  TextButton(
                    onPressed: () => ref
                        .read(notificationAdminProvider.notifier)
                        .selectAll(),
                    child: const Text('تحديد الكل'),
                  ),
                  if (canToggle) ...[
                    TextButton.icon(
                      onPressed: () => _runBulk('resend'),
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('إعادة إرسال'),
                    ),
                    TextButton.icon(
                      onPressed: () => _runBulk('pause'),
                      icon: const Icon(Icons.pause_circle_outline, size: 18),
                      label: const Text('إيقاف'),
                    ),
                  ],
                  if (canDelete)
                    TextButton.icon(
                      onPressed: () => _runBulk('delete'),
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 18,
                        color: Colors.red,
                      ),
                      label: const Text(
                        'حذف',
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref
                  .read(notificationAdminProvider.notifier)
                  .load(refresh: true),
              child: state.isLoading && state.items.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : state.error != null && state.items.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(state.error!, textAlign: TextAlign.center),
                      ),
                    )
                  : state.items.isEmpty
                  ? const Center(child: Text('لا توجد إشعارات مطابقة'))
                  : ListView.builder(
                      controller: _scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 80),
                      itemCount:
                          state.items.length + (state.isLoadingMore ? 1 : 0),
                      itemBuilder: (ctx, i) {
                        if (i >= state.items.length) {
                          return const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        final item = state.items[i];
                        final selected = state.selectedIds.contains(
                          item.notifId,
                        );
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (state.selectionMode)
                                      Checkbox(
                                        value: selected,
                                        onChanged: (_) => ref
                                            .read(
                                              notificationAdminProvider
                                                  .notifier,
                                            )
                                            .toggleSelect(item.notifId),
                                      ),
                                    Expanded(
                                      child: Text(
                                        item.title.isNotEmpty
                                            ? item.title
                                            : 'إشعار #${item.notifId}',
                                        softWrap: true,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    _StatusChip(status: item.status),
                                  ],
                                ),
                                if (item.body.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    item.body,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Wrap(
                                        spacing: 10,
                                        runSpacing: 2,
                                        children: [
                                          if (item.targetUserName.isNotEmpty)
                                            Text(
                                              item.targetUserName,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey,
                                              ),
                                            ),
                                          if (item.createdOn != null)
                                            Text(
                                              item.createdOn!,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          tooltip: 'استعراض',
                                          visualDensity: VisualDensity.compact,
                                          icon: const Icon(
                                            Icons.visibility_outlined,
                                            size: 20,
                                          ),
                                          onPressed: () => _showDetails(item),
                                        ),
                                        if (item.isFailed && canToggle)
                                          IconButton(
                                            tooltip: 'إعادة الإرسال',
                                            visualDensity:
                                                VisualDensity.compact,
                                            icon: const Icon(
                                              Icons.refresh,
                                              size: 20,
                                              color: Colors.blue,
                                            ),
                                            onPressed: () => _runAction(
                                              item.notifId,
                                              'resend',
                                            ),
                                          ),
                                        if (item.isPending && canUpdate)
                                          IconButton(
                                            tooltip: 'تعديل',
                                            visualDensity:
                                                VisualDensity.compact,
                                            icon: const Icon(
                                              Icons.edit_outlined,
                                              size: 20,
                                            ),
                                            onPressed: () =>
                                                _openCompose(editing: item),
                                          ),
                                        if (item.isPending && canToggle)
                                          IconButton(
                                            tooltip: item.isPaused
                                                ? 'استئناف'
                                                : 'إيقاف',
                                            visualDensity:
                                                VisualDensity.compact,
                                            icon: Icon(
                                              item.isPaused
                                                  ? Icons.play_arrow_outlined
                                                  : Icons.pause_circle_outline,
                                              size: 20,
                                              color: Colors.orange,
                                            ),
                                            onPressed: () => _runAction(
                                              item.notifId,
                                              item.isPaused
                                                  ? 'resume'
                                                  : 'pause',
                                            ),
                                          ),
                                        if (item.isPending && canToggle)
                                          IconButton(
                                            tooltip: 'إرسال فوري',
                                            visualDensity:
                                                VisualDensity.compact,
                                            icon: const Icon(
                                              Icons.send_outlined,
                                              size: 20,
                                              color: Colors.green,
                                            ),
                                            onPressed: () => _runAction(
                                              item.notifId,
                                              'send-now',
                                            ),
                                          ),
                                        if (canDelete)
                                          IconButton(
                                            tooltip: 'حذف',
                                            visualDensity:
                                                VisualDensity.compact,
                                            icon: const Icon(
                                              Icons.delete_outline,
                                              size: 20,
                                              color: Colors.red,
                                            ),
                                            onPressed: () =>
                                                _deleteItem(item.notifId),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      'SENT' || 'PUSHED' => ('مرسل', Colors.green),
      'NEW' => ('منتظر', Colors.blue),
      'PAUSED' => ('موقوف', Colors.orange),
      'FAILED' => ('فاشل', Colors.red),
      _ => (status, Colors.grey),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
