import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/sales_invoice_summary_model.dart';

/// بطاقات وقسم العرض المشترك داخل شاشات المبيعات — نفس روح قسم التفصيل.
/// Shared view atoms for the sales screens — the same spirit as the tailoring section.
///
/// كل النص مستجيب: `FittedBox(scaleDown)` في الخلايا حتى يظهر المحتوى مهما ضاقت المساحة.
/// Every label is responsive: cells use `FittedBox(scaleDown)` so content never gets clipped.
class SalesSectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget? trailing;
  final Widget child;

  /// لون التمييز — يُحلّى إلى الأساسي عند غيابه (لا قيمة ثابتة في الويدجت).
  /// The accent color — resolved to the app primary when omitted (never a literal).
  final Color? accent;

  const SalesSectionCard({
    super.key,
    required this.title,
    required this.icon,
    required this.child,
    this.trailing,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final accent = this.accent ?? AppColors.primary;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 16, color: accent),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      title,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 6), trailing!],
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: child,
          ),
        ],
      ),
    );
  }
}

/// شارة صغيرة بلون دلالي / a small semantically-colored chip.
class SalesChip extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const SalesChip({super.key, required this.label, required this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 12, color: color), const SizedBox(width: 4)],
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: color),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// لون حالة السداد من لوحة ألوان التطبيق / the payment-status color from AppColors.
Color salesStatusColor(SalesPaymentStatus? status) => switch (status) {
  SalesPaymentStatus.paid => AppColors.success,
  SalesPaymentStatus.partial => AppColors.warning,
  SalesPaymentStatus.unpaid => AppColors.error,
  null => AppColors.textMuted,
};

/// لون شارة نوع الفاتورة/المردود: نقدي أخضر وآجل كهرماني — من لوحة التطبيق.
/// The bill-type badge color: cash green, credit amber — from the app palette.
Color salesBillTypeColor(int? billType) =>
    billType == 2 ? AppColors.warning : AppColors.success;

/// عنصر حقل واحد داخل شبكة المعلومات / one labelled field inside the info grid.
class SalesInfoItem {
  final String label;
  final String value;

  /// قيمة مميزة تُعرض أثقل / an emphasized value rendered heavier.
  final bool emphasize;

  /// امتداد الصف كاملاً (للنصوص الطويلة مثل البيان).
  /// Span the whole row (for long free text such as the note).
  final bool span;

  const SalesInfoItem(this.label, this.value, {this.emphasize = false, this.span = false});
}

/// شبكة حقول مرتبة: حقلان في السطر على الشاشات العريضة وحقل واحد على الضيقة،
/// مع فواصل خفيفة بين السطور — العرض يبقى جميلاً ومنظماً مهما اختلف المحتوى.
/// An organized field grid: two fields per line on wide screens, one on narrow ones,
/// with light separators — tidy however the content varies.
class SalesInfoGrid extends StatelessWidget {
  final List<SalesInfoItem> items;

  /// عدد الأعمدة: 2 افتراضياً، و1 للشاشات الضيقة أو القوائم القصيرة.
  /// Column count: 2 by default; 1 for narrow screens or short lists.
  final int columns;

  const SalesInfoGrid({super.key, required this.items, this.columns = 2});

  @override
  Widget build(BuildContext context) {
    // توزيع العناصر: العناصر الممتدة تأخذ سطراً كاملاً، والبقية تُجمع في أسطر بأعمدة.
    // Distribute: spanning items take a full line; the rest are grouped per line.
    final lines = <List<SalesInfoItem>>[];
    var pending = <SalesInfoItem>[];

    void flush() {
      if (pending.isEmpty) return;
      lines.add(pending);
      pending = <SalesInfoItem>[];
    }

    for (final item in items) {
      if (item.span) {
        flush();
        lines.add([item]);
        continue;
      }
      pending.add(item);
      if (pending.length >= columns) flush();
    }
    flush();

    final children = <Widget>[];
    for (var i = 0; i < lines.length; i++) {
      if (i > 0) children.add(const Divider(height: 12, thickness: 0.7, color: AppColors.divider));
      final line = lines[i];
      children.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var c = 0; c < line.length; c++) ...[
              if (c > 0) const SizedBox(width: 14),
              Expanded(child: _field(line[c])),
            ],
          ],
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }

  Widget _field(SalesInfoItem item) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          item.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 10,
            color: AppColors.textMuted,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          item.value.isEmpty ? '—' : item.value,
          style: TextStyle(
            fontSize: 12.5,
            height: 1.25,
            fontWeight: item.emphasize ? FontWeight.bold : FontWeight.w700,
            color: item.emphasize ? AppColors.primary : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

/// كتلة الخلاصة المالية: صفوف مرتبة للقيم ثم صافٍ مميز داخل صندوق ملون.
/// The financial summary: tidy value rows, then an emphasized net inside a tinted box.
class SalesTotalsGrid extends StatelessWidget {
  /// القيم العادية: الإجمالي/الخصم/المدفوع/المتبقي…
  /// The regular values: gross/discount/paid/remaining…
  final List<SalesInfoItem> items;

  /// القيمة المميزة (الصافي) التي تُعرض داخل الصندوق.
  /// The highlighted value (the net) rendered inside the box.
  final SalesInfoItem highlight;

  const SalesTotalsGrid({super.key, required this.items, required this.highlight});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += 2) {
      final line = items.sublist(i, (i + 2).clamp(0, items.length));
      if (i > 0) rows.add(const Divider(height: 10, thickness: 0.7, color: AppColors.divider));
      rows.add(
        Row(
          children: [
            for (var c = 0; c < line.length; c++) ...[
              if (c > 0) const SizedBox(width: 14),
              Expanded(child: _money(line[c])),
            ],
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...rows,
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Icon(Icons.savings_outlined, size: 16, color: AppColors.primary),
              const SizedBox(width: 7),
              Text(
                highlight.label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  highlight.value.isEmpty ? '—' : highlight.value,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _money(SalesInfoItem item) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          item.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 10,
            color: AppColors.textMuted,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            item.value.isEmpty ? '—' : item.value,
            maxLines: 1,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: item.emphasize ? FontWeight.bold : FontWeight.w700,
              color: item.emphasize ? AppColors.primary : AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
