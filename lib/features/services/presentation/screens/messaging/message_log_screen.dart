import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/constants/permission_codes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/widgets/permission_gate.dart';
import '../../../data/models/message_filter.dart';
import '../../../data/models/message_model.dart';
import '../../../data/repositories/service_result.dart';
import '../../../providers/messages_provider.dart';
import '../../../providers/providers_provider.dart';
import '../../../providers/service_config_provider.dart';
import '../../../providers/services_providers.dart';
import '../../widgets/message_card.dart';
import '../../widgets/message_detail_dialog.dart';
import '../../widgets/message_edit_dialog.dart';
import '../../widgets/message_filter_sheet.dart';
import '../../widgets/message_status_chip.dart';
import '../../widgets/wide_dialog.dart';
import 'message_compose_screen.dart';

/// سجل رسائل قناة واحدة — تصفية متقدمة + فرز + تحديد متعدد + إجراءات لكل رسالة
/// A single channel's message log — advanced filters, sorting, multi-select, per-message actions.
///
/// لا مؤقّت تلقائي: الطابور تستهلكه مهمة أوراكل، فالسحب للتحديث يكفي ويمنع التنافس.
/// No auto-timer: the Oracle job drains the queue, so pull-to-refresh is enough.
class MessageLogScreen extends ConsumerStatefulWidget {
  const MessageLogScreen({required this.channel, super.key});

  final MessageChannel channel;

  @override
  ConsumerState<MessageLogScreen> createState() => _MessageLogScreenState();
}

class _MessageLogScreenState extends ConsumerState<MessageLogScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  Timer? _debounce;

  bool get _isWhatsapp => widget.channel == MessageChannel.whatsapp;

  String get _title => _isWhatsapp ? 'رسائل واتساب' : 'الرسائل النصية';

  String get _createCode => _isWhatsapp ? Perm.whatsappCreate : Perm.smsCreate;

  MessagesNotifier get _notifier => ref.read(messagesProvider(widget.channel).notifier);

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    // المزود عائلي وغير autoDispose: نص البحث وحالة التبويب بقيا من آخر فتح،
    // فظهرت قائمة مُصفّاة تحت حقل فارغ. `reload: true` يعيد جلب الصفحة الأولى.
    // The provider is a non-autoDispose family: the last search and tab survived the previous open.
    Future.microtask(() => _notifier.resetTransient(reload: true));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final position = _scrollCtrl.position;
    if (position.pixels >= position.maxScrollExtent - 240) {
      _notifier.loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(messagesProvider(widget.channel));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(_title),
        actions: [
          if (state.rows.isNotEmpty)
            IconButton(
              tooltip: state.selectionMode ? 'إنهاء التحديد' : 'تحديد متعدد',
              icon: Icon(
                state.selectionMode
                    ? Icons.check_box_rounded
                    : Icons.check_box_outline_blank_rounded,
                size: 21,
              ),
              onPressed: () => state.selectionMode
                  ? _notifier.exitSelectionMode()
                  : _notifier.enterSelectionMode(),
            ),
          IconButton(
            tooltip: 'تحديث',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _notifier.refresh,
          ),
        ],
      ),
      floatingActionButton: state.selectionMode
          ? null
          : PermissionGate(
              code: _createCode,
              child: FloatingActionButton(
                heroTag: 'compose_${widget.channel.name}',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => MessageComposeScreen(channel: widget.channel),
                  ),
                ),
                backgroundColor: AppColors.primary,
                child: const Icon(Icons.send_rounded),
              ),
            ),
      body: Column(
        children: [
          _SearchRow(
            controller: _searchCtrl,
            filter: state.filter,
            onSearch: (q) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 300), () => _notifier.search(q));
            },
            onOpenFilters: () => _openFilters(state.filter),
          ),
          MessageStatusChips(
            value: state.filter.status,
            counts: state.page.counts,
            isWhatsapp: _isWhatsapp,
            onChanged: _notifier.setStatus,
          ),
          if (state.selectionMode) _SelectionBar(state: state, notifier: _notifier),
          Expanded(child: _buildBody(state)),
        ],
      ),
    );
  }

  Widget _buildBody(MessagesState state) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off_rounded, size: 48, color: AppColors.error),
              const SizedBox(height: 12),
              Text(state.error!, textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: _notifier.refresh, child: const Text('إعادة المحاولة')),
            ],
          ),
        ),
      );
    }

    if (state.rows.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.inbox_outlined, size: 54, color: AppColors.textMuted),
            const SizedBox(height: 12),
            Text(
              state.filter.activeCount > 0 || state.filter.status != 'all'
                  ? 'لا رسائل تطابق هذه التصفية'
                  : 'لا توجد رسائل',
              style: const TextStyle(color: AppColors.textMuted),
            ),
            if (state.filter.activeCount > 0) ...[
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => _notifier
                    .applyFilter(state.filter.clearedAdvanced().copyWith(status: 'all')),
                child: const Text('مسح الفلاتر'),
              ),
            ],
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async => _notifier.refresh(),
      child: ListView.separated(
        controller: _scrollCtrl,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
        itemCount: state.rows.length + (state.isLoadingMore ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (_, index) {
          if (index >= state.rows.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            );
          }

          final message = state.rows[index];

          return MessageCard(
            message: message,
            selectionMode: state.selectionMode,
            selected: state.selected.contains(message.id),
            busy: state.busy.contains(message.id),
            onToggleSelection: () => _notifier.toggleSelection(message.id),
            onLongPress: () => _notifier.toggleSelection(message.id),
            onAction: (action) => _handleAction(action, message),
          );
        },
      ),
    );
  }

  // ── الفلاتر / filters ───────────────────────────────────────────────────────

  Future<void> _openFilters(MessageFilter current) async {
    final providers = ref.read(providersListProvider).providers;
    // خدمات القناة فقط: النصية URL/FIREBASE وواتساب WHATSAPP — لا قائمة موحّدة
    // Only this channel's services: SMS is URL/FIREBASE, WhatsApp is WHATSAPP.
    final services = ref
        .read(serviceConfigProvider)
        .services
        .where((s) => _isWhatsapp
            ? (s.serviceType ?? '').toUpperCase() == 'WHATSAPP'
            : const ['URL', 'FIREBASE'].contains((s.serviceType ?? '').toUpperCase()))
        .toList();

    final result = await showModalBottomSheet<MessageFilter>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => MessageFilterSheet(
        initial: current,
        providers: providers,
        services: services,
        isWhatsapp: _isWhatsapp,
      ),
    );

    if (result != null) _notifier.applyFilter(result);
  }

  // ── الإجراءات / actions ─────────────────────────────────────────────────────

  Future<void> _handleAction(MessageAction action, MessageModel message) async {
    switch (action) {
      case MessageAction.view:
        await _openDetail(message);
      case MessageAction.edit:
        await _openEdit(message);
      case MessageAction.delete:
        await _confirm(
          title: 'حذف الرسالة #${message.id}',
          body: message.isFromArchive
              ? 'ستُحذف من الأرشيف نهائياً، ويُحفظ أثرها في سجل النشاط. لا يمكن التراجع.'
              : 'ستُحذف من الطابور ولن تُرسل. لا يمكن التراجع.',
          confirmLabel: 'حذف',
          danger: true,
          action: () => _notifier.deleteMessage(message.id),
        );
      case MessageAction.pause:
        await _run(() => _notifier.pauseMessage(message.id));
      case MessageAction.resume:
        await _run(() => _notifier.resumeMessage(message.id));
      case MessageAction.sendNow:
        await _confirm(
          title: 'إرسال الآن #${message.id}',
          body: 'سيُرسل فوراً عبر بوابة واتساب بدل انتظار دورة الطابور. المفتاح يجب أن يكون صالحاً.',
          confirmLabel: 'إرسال الآن',
          action: () => _notifier.sendNow(message.id),
        );
      case MessageAction.resend:
        await _confirm(
          title: 'إعادة إرسال #${message.id}',
          body: message.isFromArchive
              ? 'ستُنقل الرسالة نفسها (بنفس المعرّف) من الأرشيف إلى الطابور وتُرسل من جديد. إن كانت قد وصلت سابقاً فقد يستلم العميل نسخة ثانية.'
              : 'ستُعاد الرسالة نفسها (بنفس المعرّف) إلى الطابور فوراً وتُصفّر محاولاتها. إن كانت قد وصلت سابقاً فقد يستلم العميل نسخة ثانية.',
          confirmLabel: 'إعادة إرسال',
          action: () => _notifier.resend(message.id),
        );
    }
  }

  Future<void> _openDetail(MessageModel message) async {
    await showWideDialog<void>(
      context: context,
      title: 'تفاصيل الرسالة #${message.id}',
      icon: Icons.receipt_long_rounded,
      maxWidth: 780,
      builder: (_) => MessageDetailDialog(
        message: message,
        channel: widget.channel,
        onAction: (action, full) => _handleAction(action, full),
      ),
    );
  }

  Future<void> _openEdit(MessageModel summary) async {
    final repo = _isWhatsapp
        ? ref.read(whatsappRepositoryProvider)
        : ref.read(smsRepositoryProvider);

    final full = await repo.fetchMessage(summary.id) ?? summary;

    if (!mounted) return;

    final saved = await showWideDialog<bool>(
      context: context,
      title: 'تعديل الرسالة #${full.id}',
      icon: Icons.edit_outlined,
      maxWidth: 720,
      builder: (_) => MessageEditDialog(
        message: full,
        isWhatsapp: _isWhatsapp,
        onSubmit: (payload) => _notifier.updateMessage(full.id, payload),
      ),
    );

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حفظ التعديلات')),
      );
    }
  }

  Future<void> _confirm({
    required String title,
    required String body,
    required String confirmLabel,
    required Future<ServiceResult> Function() action,
    bool danger = false,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              confirmLabel,
              style: danger ? const TextStyle(color: AppColors.error) : null,
            ),
          ),
        ],
      ),
    );

    if (ok == true) await _run(action);
  }

  Future<void> _run(Future<ServiceResult> Function() action) async {
    final result = await action();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.message)));
  }
}

/// صف البحث وزر التصفية
/// The search row and the filter button.
class _SearchRow extends StatelessWidget {
  const _SearchRow({
    required this.controller,
    required this.filter,
    required this.onSearch,
    required this.onOpenFilters,
  });

  final TextEditingController controller;
  final MessageFilter filter;
  final ValueChanged<String> onSearch;
  final VoidCallback onOpenFilters;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onSearch,
              decoration: InputDecoration(
                hintText: 'بحث باسم العميل أو الرقم أو النص...',
                hintStyle: const TextStyle(fontSize: 13, color: AppColors.textMuted),
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                isDense: true,
                filled: true,
                fillColor: AppColors.surfaceSubtle,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Badge(
            isLabelVisible: filter.activeCount > 0,
            label: Text('${filter.activeCount}'),
            child: IconButton.filledTonal(
              tooltip: 'تصفية وفرز',
              onPressed: onOpenFilters,
              icon: const Icon(Icons.tune_rounded, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}

/// شريط التحديد المتعدد — إجراءات مشتركة فقط
/// The multi-select bar — shared actions only.
class _SelectionBar extends StatelessWidget {
  const _SelectionBar({required this.state, required this.notifier});

  final MessagesState state;
  final MessagesNotifier notifier;

  bool _allAllow(MessageAction action) {
    final rows = state.rows.where((r) => state.selected.contains(r.id));
    return rows.isNotEmpty && rows.every((r) => r.can(action));
  }

  @override
  Widget build(BuildContext context) {
    final count = state.selected.length;

    // شريط أفقي قابل للتمرير بدل Row ثابت: عدد الأيقونات يتغيّر حسب الحالة وكان يتجاوز عرض الجوال
    // A horizontally scrollable bar instead of a fixed Row: the icon count varies by status and used
    // to overflow the phone width.
    return Container(
      color: AppColors.primary.withValues(alpha: 0.06),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            const SizedBox(width: 6),
            Text(
              'محدد: $count',
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
            ),
            TextButton(
              onPressed:
                  notifier.allOnPageSelected ? notifier.clearSelection : notifier.selectAllOnPage,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                minimumSize: const Size(0, 30),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: Text(
                notifier.allOnPageSelected ? 'إلغاء الكل' : 'تحديد الصفحة',
                style: const TextStyle(fontSize: 11),
              ),
            ),
            if (_allAllow(MessageAction.resend))
              _barIcon(
                tooltip: 'إعادة إرسال المحدد',
                icon: Icons.replay_rounded,
                color: const Color(0xFF2563EB),
                onPressed: count == 0 ? null : () => notifier.bulkResend(state.selected.toList()),
              ),
            if (_allAllow(MessageAction.pause))
              _barIcon(
                tooltip: 'إيقاف المحدد',
                icon: Icons.pause_circle_outline_rounded,
                color: AppColors.warning,
                onPressed: count == 0 ? null : () => notifier.bulkPause(state.selected.toList()),
              ),
            if (_allAllow(MessageAction.delete))
              _barIcon(
                tooltip: 'حذف المحدد',
                icon: Icons.delete_outline_rounded,
                color: AppColors.error,
                onPressed: count == 0 ? null : () => _confirmDelete(context),
              ),
            _barIcon(
              tooltip: 'إنهاء التحديد',
              icon: Icons.close_rounded,
              color: AppColors.textSecondary,
              onPressed: notifier.exitSelectionMode,
            ),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }

  Widget _barIcon({
    required String tooltip,
    required IconData icon,
    required Color color,
    required VoidCallback? onPressed,
  }) {
    return IconButton(
      tooltip: tooltip,
      iconSize: 18,
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.all(4),
      constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
      onPressed: onPressed,
      icon: Icon(icon, color: color),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('حذف ${state.selected.length} رسالة'),
        content: const Text(
          'سيُحذف المحدد نهائياً، ويُسجَّل أثر كل رسالة في سجل النشاط. لا يمكن التراجع.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حذف', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );

    if (ok == true) await notifier.bulkDelete(state.selected.toList());
  }
}
