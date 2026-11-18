import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive.dart';

/// عناصر واجهة مشتركة داخل قسم المشتريات فقط
/// Shared UI atoms used only inside the purchases module.
///
/// القاعدة الحاكمة: لا يُخفى نص بيانات بـ ellipsis؛ القيم أحادية السطر تُصغَّر بـ FittedBox
/// والأسماء الطويلة تلتف.
/// The governing rule: no data text is hidden with an ellipsis — single-line values scale down
/// through FittedBox and long names wrap.
class PurchaseUi {
  PurchaseUi._();

  static const EdgeInsets cardPadding = EdgeInsets.all(14);

  /// بطاقة قسم قابلة للنقر — تُستخدم في اللوحة والقوائم
  /// A tappable section card — used on the dashboard and in lists.
  static Widget actionCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
    Color? accent,
  }) {
    final color = accent ?? AppColors.primary;

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: cardPadding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      softWrap: true,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        maxLines: 2,
                        softWrap: true,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_left_rounded, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }

  /// شريحة حالة (مرحّلة/غير مرحّلة، نقدي/آجل، مورد مشترك)
  /// A status chip (posted/unposted, cash/credit, shared supplier).
  static Widget chip(
    String text, {
    Color? color,
    IconData? icon,
  }) {
    final tint = color ?? AppColors.primary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: tint.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: tint),
            const SizedBox(width: 3),
          ],
          Text(
            text,
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: tint),
          ),
        ],
      ),
    );
  }

  /// صف «عنوان: قيمة» — القيمة لا تُقصّ
  /// A label/value row — the value is never clipped.
  static Widget fieldRow(String label, String? value, {bool emphasize = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              (value == null || value.trim().isEmpty) ? '—' : value,
              softWrap: true,
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.textPrimary,
                fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// رقبعة إجمالي في شريط المجاميع
  /// A totals pill on the totals bar.
  static Widget totalPill(String label, String value, {Color? color}) {
    final tint = color ?? AppColors.primary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label ',
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: tint,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// حالة تحميل موحّدة
  /// A uniform loading state.
  static Widget loading(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(28),
        child: CircularProgressIndicator(strokeWidth: 2.4),
      ),
    );
  }

  /// حالة فارغة موحّدة
  /// A uniform empty state.
  static Widget empty(String message, {IconData icon = Icons.inbox_outlined}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: AppColors.textSecondary.withValues(alpha: 0.5)),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              softWrap: true,
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  /// حالة خطأ موحّدة مع إعادة المحاولة
  /// A uniform error state with retry.
  static Widget error(String message, VoidCallback onRetry) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, size: 38, color: AppColors.error),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              softWrap: true,
              style: TextStyle(fontSize: 12.5, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }

  /// شبكة متكيّفة لبطاقات اللوحة — 1 أو 2 أو 3 أعمدة حسب العرض
  /// An adaptive card grid — one, two or three columns by width.
  static int columnsFor(BuildContext context) {
    if (Responsive.isMobile(context)) return 1;

    final width = MediaQuery.sizeOf(context).width;

    return width < 1180 ? 2 : 3;
  }
}
