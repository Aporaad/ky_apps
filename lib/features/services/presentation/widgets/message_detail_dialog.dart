import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../providers/messages_provider.dart';
import '../../providers/services_providers.dart';
import '../../data/models/message_model.dart';
import '../../data/models/message_trail_model.dart';
import 'wide_dialog.dart';

/// نافذة استعراض رسالة — كل التفاصيل في أقسام، ومعها المحاولات وتاريخ الحالات
/// The message detail dialog — every field in sections, plus attempts and status history.
class MessageDetailDialog extends ConsumerStatefulWidget {
  const MessageDetailDialog({
    required this.message,
    required this.channel,
    required this.onAction,
    super.key,
  });

  final MessageModel message;
  final MessageChannel channel;
  final void Function(MessageAction action, MessageModel full) onAction;

  @override
  ConsumerState<MessageDetailDialog> createState() => _MessageDetailDialogState();
}

class _MessageDetailDialogState extends ConsumerState<MessageDetailDialog> {
  late Future<_DetailData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  bool get _isWhatsapp => widget.channel == MessageChannel.whatsapp;

  Future<_DetailData> _load() async {
    final repo = _isWhatsapp
        ? ref.read(whatsappRepositoryProvider)
        : ref.read(smsRepositoryProvider);

    final message = await repo.fetchMessage(widget.message.id) ?? widget.message;

    List<MessageAttemptModel> attempts = const [];
    List<MessageHistoryModel> history = const [];

    if (_isWhatsapp) {
      try {
        // نجمع الطلبين بالتوازي مع أنواع صريحة (Future.wait بلا نوع يُفشل الاستدلال)
        // Run both requests in parallel with explicit types (an untyped Future.wait fails inference).
        final attemptsFuture = repo.fetchAttempts(widget.message.id);
        final historyFuture = repo.fetchHistory(widget.message.id);

        attempts = await attemptsFuture;
        history = await historyFuture;
      } catch (_) {
        // السجلّان تشخيصيان: غيابهما لا يمنع عرض الرسالة
        // The trails are diagnostic: their absence must not block the message itself.
      }
    }

    return _DetailData(message: message, attempts: attempts, history: history);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_DetailData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(
            height: 220,
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final data = snapshot.data ??
            _DetailData(
              message: widget.message,
              attempts: const [],
              history: const [],
            );
        final m = data.message;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            DialogSection(
              title: 'الهوية',
              icon: Icons.badge_outlined,
              child: Column(
                children: [
                  DialogRow('المعرّف', '#${m.id}'),
                  DialogRow('المصدر', m.isFromArchive ? 'الأرشيف (نهائي)' : 'الطابور'),
                  DialogRow('الحالة', m.status.labelAr),
                  if (m.queueStatus != null) DialogRow('حالة المعالجة', m.queueStatus!),
                  if (m.isSent != null) DialogRow('راية النقل (IS_SENT)', m.isSent!),
                  DialogRow('تاريخ الإنشاء', m.createdAt ?? '—'),
                  DialogRow('تاريخ التعديل / الإرسال', m.updatedAt ?? '—'),
                ],
              ),
            ),
            DialogSection(
              title: 'المستلم',
              icon: Icons.person_outline_rounded,
              child: Column(
                children: [
                  if (m.isGroup) ...[
                    const DialogRow('النوع', 'مجموعة واتساب'),
                    DialogRow('اسم المجموعة', m.groupName ?? '—'),
                    DialogRow('معرّف المجموعة', m.groupId?.toString() ?? '—'),
                  ] else ...[
                    DialogRow('الرقم', m.mobileNo ?? '—'),
                    if (_isWhatsapp && m.mobileNo != null)
                      DialogRow('معرّف المحادثة', '${m.mobileNo}@c.us'),
                    DialogRow('اسم العميل', m.customerName ?? '—'),
                  ],
                ],
              ),
            ),
            DialogSection(
              title: 'الإرسال',
              icon: Icons.send_outlined,
              child: Column(
                children: [
                  DialogRow(
                    'المزوّد',
                    m.providerName != null
                        ? '${m.providerName} (#${m.providerId ?? '—'})'
                        : (m.providerId?.toString() ?? '—'),
                  ),
                  DialogRow(
                    'الخدمة',
                    m.serviceName != null
                        ? '${m.serviceName}${m.serviceType != null ? ' · ${m.serviceType}' : ''}'
                        : (m.serviceId?.toString() ?? '—'),
                  ),
                  DialogRow(
                    'المحاولات',
                    m.attempts == null
                        ? '—'
                        : '${m.attempts}${m.attemptLimit != null ? ' / ${m.attemptLimit}' : ''}',
                  ),
                  if (m.nextAttemptAt != null) DialogRow('المحاولة القادمة', m.nextAttemptAt!),
                  if (m.sendLock != null) DialogRow('قفل الإرسال', m.sendLock!),
                  if (m.claimedBy != null) DialogRow('استلمها', m.claimedBy!),
                  if (m.claimedAt != null) DialogRow('وقت الاستلام', m.claimedAt!),
                  if (m.sendingAt != null) DialogRow('بدء الإرسال', m.sendingAt!),
                  if (m.requestId != null) DialogRow('بصمة الطلب', m.requestId!),
                  if (m.providerMsgId != null) DialogRow('معرّف البوابة', m.providerMsgId!),
                  if (m.refType != null || m.refId != null)
                    DialogRow('المرجع', '${m.refType ?? ''} ${m.refId ?? ''}'.trim()),
                ],
              ),
            ),
            DialogSection(
              title: 'المحتوى',
              icon: Icons.article_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SelectableText(
                    m.messageText.isEmpty ? '—' : m.messageText,
                    style: const TextStyle(fontSize: 13, height: 1.5),
                  ),
                  if (m.caption != null) ...[
                    const SizedBox(height: 8),
                    DialogRow('التعليق', m.caption!),
                  ],
                  if (m.fileName != null) DialogRow('الملف', m.fileName!),
                  if (m.fileType != null) DialogRow('نوع الملف', m.fileType!),
                  if (m.filePath != null) DialogRow('المسار', m.filePath!),
                ],
              ),
            ),
            if (m.lastErrorCode != null || m.errorMsg != null)
              DialogSection(
                title: 'التشخيص',
                icon: Icons.error_outline_rounded,
                child: Column(
                  children: [
                    if (m.lastErrorCode != null)
                      DialogRow('رمز الخطأ', m.lastErrorCode!, isError: true),
                    if (m.errorMsg != null) DialogRow('النص', m.errorMsg!, isError: true),
                  ],
                ),
              ),
            if (_isWhatsapp && data.attempts.isNotEmpty)
              DialogSection(
                title: 'المحاولات (${data.attempts.length})',
                icon: Icons.history_toggle_off_rounded,
                child: Column(
                  children: [
                    for (final a in data.attempts.take(20))
                      DialogRow(
                        '${a.at ?? ''} · ${a.attemptNo ?? ''}',
                        '${a.stage ?? ''} → ${a.resultCode ?? ''}'
                        '${a.httpCode != null ? ' (${a.httpCode})' : ''}'
                        '${a.errorText != null ? ' · ${a.errorText}' : ''}',
                        isError: (a.httpCode ?? 0) >= 400,
                      ),
                  ],
                ),
              ),
            if (_isWhatsapp && data.history.isNotEmpty)
              DialogSection(
                title: 'تاريخ الحالات (${data.history.length})',
                icon: Icons.timeline_rounded,
                child: Column(
                  children: [
                    for (final h in data.history.take(20))
                      DialogRow(
                        h.at ?? '',
                        '${h.oldStatus ?? '—'} → ${h.newStatus ?? '—'}'
                        '${h.machine != null ? ' · ${h.machine}' : ''}',
                      ),
                  ],
                ),
              ),
            if (m.actions.isNotEmpty) _buildActions(m),
          ],
        );
      },
    );
  }

  Widget _buildActions(MessageModel m) {
    final actions = m.actions.where((a) => a != MessageAction.view).toList();
    if (actions.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final action in actions)
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                widget.onAction(action, m);
              },
              icon: Icon(_iconOf(action), size: 17),
              label: Text(action.labelAr),
              style: OutlinedButton.styleFrom(
                foregroundColor: action == MessageAction.delete ? AppColors.error : null,
                side: BorderSide(
                  color: action == MessageAction.delete ? AppColors.error : AppColors.border,
                ),
              ),
            ),
        ],
      ),
    );
  }

  IconData _iconOf(MessageAction action) => switch (action) {
        MessageAction.view => Icons.visibility_outlined,
        MessageAction.edit => Icons.edit_outlined,
        MessageAction.delete => Icons.delete_outline_rounded,
        MessageAction.pause => Icons.pause_circle_outline_rounded,
        MessageAction.resume => Icons.play_circle_outline_rounded,
        MessageAction.sendNow => Icons.bolt_rounded,
        MessageAction.resend => Icons.replay_rounded,
      };
}

/// البيانات المجمّعة للنافذة
/// The dialog's aggregated data.
class _DetailData {
  const _DetailData({required this.message, required this.attempts, required this.history});

  final MessageModel message;
  final List<MessageAttemptModel> attempts;
  final List<MessageHistoryModel> history;
}
