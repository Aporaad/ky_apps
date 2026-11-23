import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/message_model.dart';

/// لون كل حالة — مطابق لدلالات الخادم
/// The colour of each status — matching the server's semantics.
Color messageStatusColor(MessageStatus status) => switch (status) {
      MessageStatus.pending => const Color(0xFF2563EB),
      MessageStatus.paused => AppColors.textMuted,
      MessageStatus.sending => AppColors.warning,
      MessageStatus.unknown => const Color(0xFF7C3AED),
      MessageStatus.failed => AppColors.error,
      MessageStatus.sent => AppColors.success,
      MessageStatus.invalid => const Color(0xFFEA580C),
      MessageStatus.duplicate => AppColors.textSecondary,
    };

/// شارة حالة صغيرة
/// A small status badge.
class MessageStatusBadge extends StatelessWidget {
  const MessageStatusBadge({required this.status, super.key});

  final MessageStatus status;

  @override
  Widget build(BuildContext context) {
    final color = messageStatusColor(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.labelAr,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
      ),
    );
  }
}

/// شرائح الحالة — أربع للنصية وخمس لواتساب، بلا تبويبات زائدة
/// Status segments — four for SMS and five for WhatsApp, with no extra tabs.
///
/// الأزرار المطلوبة فقط: «مرسلة/منتظرة/فاشلة» (+ «ليست على واتساب» عند واتساب). الحالات الأخرى
/// (`PAUSED`/`SENDING`/`UNKNOWN`/`DUP`) ما تزال موجودة في الخادم وتظهر تحت «الكل» بشارتها فوق
/// البطاقة، لكنها ليست تبويبات لأنها حالات عارضة لا يبحث عنها المستخدم.
/// Only the requested tabs exist. The other states still come from the server and appear under
/// "all" with their badge on the card; they are transient states, not destinations.
class MessageStatusChips extends StatelessWidget {
  const MessageStatusChips({
    required this.value,
    required this.counts,
    required this.onChanged,
    required this.isWhatsapp,
    super.key,
  });

  final String value;
  final Map<String, int> counts;
  final ValueChanged<String> onChanged;
  final bool isWhatsapp;

  static const _labels = <String, String>{
    'all': 'الكل',
    'sent': 'المرسلة',
    'pending': 'المنتظرة',
    'failed': 'الفاشلة',
    'invalid': 'ليست على واتساب',
  };

  /// ترتيب التبويبات كما طُلب
  /// The tab order exactly as requested.
  List<String> get _keys => isWhatsapp
      ? const ['all', 'sent', 'pending', 'failed', 'invalid']
      : const ['all', 'sent', 'pending', 'failed'];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          for (final key in _keys)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: ChoiceChip(
                selected: value == key,
                onSelected: (_) => onChanged(key),
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                label: Text(
                  '${_labels[key]} ${counts[key] ?? 0}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: value == key ? FontWeight.bold : FontWeight.normal,
                    color: value == key ? Colors.white : AppColors.textSecondary,
                  ),
                ),
                selectedColor: AppColors.primary,
                backgroundColor: AppColors.surfaceSubtle,
                side: BorderSide(color: value == key ? AppColors.primary : AppColors.border),
              ),
            ),
        ],
      ),
    );
  }
}
