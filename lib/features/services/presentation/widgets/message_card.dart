import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/message_model.dart';
import 'message_status_chip.dart';

/// بطاقة رسالة واحدة — الحالة والنص ومعها شريط أيقونات صغير
/// One message card — status, text, and a compact action bar.
///
/// الأيقونات تأتي من `message.actions` التي حسبها الخادم من مصفوفة الحالة **مضروبة في صلاحيات
/// المستخدم**، فلا تُرسم أيقونة لا يملك صاحبها كودها ولا إجراءً لا ينطبق على الحالة.
/// The icons come from the server-computed `message.actions` (the status matrix intersected with the
/// caller's grants), so nothing is drawn that the user may not do or that the state forbids.
class MessageCard extends StatelessWidget {
  const MessageCard({
    required this.message,
    required this.onAction,
    required this.onLongPress,
    this.selectionMode = false,
    this.selected = false,
    this.busy = false,
    this.onToggleSelection,
    super.key,
  });

  final MessageModel message;
  final ValueChanged<MessageAction> onAction;
  final VoidCallback onLongPress;
  final bool selectionMode;
  final bool selected;
  final bool busy;
  final VoidCallback? onToggleSelection;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: selectionMode ? onToggleSelection : () => onAction(MessageAction.view),
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 6),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary.withValues(alpha: 0.05) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (selectionMode) ...[
                    SizedBox(
                      width: 28,
                      height: 28,
                      child: Checkbox(
                        value: selected,
                        onChanged: (_) => onToggleSelection?.call(),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                  MessageStatusBadge(status: message.status),
                  if (message.isGroup) ...[
                    const SizedBox(width: 4),
                    const _GroupBadge(),
                  ],
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '#${message.id}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                    ),
                  ),
                  const SizedBox(width: 6),
                  // التاريخ المعروض هو **وقت الإرسال/التعديل** لا وقت الإنشاء
                  // The date shown is the send/update time, never the creation time.
                  Text(
                    message.updatedAt ?? message.createdAt ?? '',
                    style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                message.messageText.isEmpty ? '—' : message.messageText,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, height: 1.4, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 4),
              Text(
                [
                  message.isGroup
                      ? (message.groupName ?? 'مجموعة #${message.groupId ?? '—'}')
                      : (message.mobileNo ?? '—'),
                  if (message.customerName != null &&
                      (!message.isGroup || message.customerName != message.groupName))
                    message.customerName!,
                  if (message.attempts != null)
                    'محاولات ${message.attempts}${message.attemptLimit != null ? '/${message.attemptLimit}' : ''}',
                  if (message.isFromArchive) 'أرشيف' else 'طابور',
                ].join(' • '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
              if (message.hasFile)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    '📎 ${message.fileName ?? message.filePath}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                  ),
                ),
              if (message.lastErrorCode != null || message.errorMsg != null)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    '⚠ ${message.lastErrorCode ?? ''} ${message.errorMsg ?? ''}'.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: AppColors.error),
                  ),
                ),
              if (message.actions.isNotEmpty) ...[
                const Divider(height: 12),
                // Wrap لا Row: عدد الأيقونات يختلف حسب الحالة، والصف الواحد كان يتجاوز العرض على الجوال
                // Wrap, not Row: the icon count varies by status and a single row overflowed on phones.
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 2,
                  children: [
                    for (final action in message.actions)
                      _ActionIcon(
                        action: action,
                        busy: busy,
                        onTap: () => onAction(action),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// وسم صغير يميّز رسائل المجموعات عن رسائل الأرقام
/// A small badge that marks group messages apart from number messages.
class _GroupBadge extends StatelessWidget {
  const _GroupBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.whatsapp.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.groups_rounded, size: 11, color: Color(0xFF128C7E)),
          SizedBox(width: 2),
          Text(
            'مجموعة',
            style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Color(0xFF128C7E)),
          ),
        ],
      ),
    );
  }
}

/// أيقونة إجراء واحدة — صغيرة وبعنوان تلميحي
/// One action icon — small, with a tooltip.
class _ActionIcon extends StatelessWidget {
  const _ActionIcon({required this.action, required this.onTap, this.busy = false});

  final MessageAction action;
  final VoidCallback onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (action) {
      MessageAction.view => (Icons.visibility_outlined, AppColors.textSecondary),
      MessageAction.edit => (Icons.edit_outlined, AppColors.accent),
      MessageAction.delete => (Icons.delete_outline_rounded, AppColors.error),
      MessageAction.pause => (Icons.pause_circle_outline_rounded, AppColors.warning),
      MessageAction.resume => (Icons.play_circle_outline_rounded, AppColors.success),
      MessageAction.sendNow => (Icons.bolt_rounded, const Color(0xFF7C3AED)),
      MessageAction.resend => (Icons.replay_rounded, const Color(0xFF2563EB)),
    };

    return IconButton(
      tooltip: action.labelAr,
      iconSize: 18,
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.all(6),
      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
      onPressed: busy ? null : onTap,
      icon: Icon(icon, color: color),
    );
  }
}
