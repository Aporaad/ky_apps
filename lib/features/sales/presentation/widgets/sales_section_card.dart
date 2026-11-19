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

  /// عنوان المجموعة التي يسبقها شريط عنوان — نفس تقسيم مولّد PDF
  /// The group this field starts, printed under a gold caption band — the very grouping
  /// the PDF builder applies, so screen and print stay two faces of one document.
  final String? section;

  /// يبدأ سطراً جديداً — يعزل زوج «البيان / أدخلها» في آخر قسم التفاصيل.
  /// Starts a fresh row — isolates the «البيان / أدخلها» pair at the end of the
  /// details section.
  final bool startsRow;

  /// الوزن النسبي داخل السطر (البيان 3 وأدخلها 1).
  /// Relative width inside its row (the note 3, «أدخلها» 1).
  final int flex;

  /// يلتف النص على أسطر بدل تصغيره بـ`FittedBox` — للبيان الطويل.
  /// Wrap the value instead of shrinking it with `FittedBox` — for a long note.
  final bool wrap;

  const SalesInfoItem(
    this.label,
    this.value, {
    this.emphasize = false,
    this.span = false,
    this.section,
    this.startsRow = false,
    this.flex = 1,
    this.wrap = false,
  });
}

/// شبكة حقول مرتبة: 3 حقول على الأقل في السطر لتقليل الارتفاع لأقصى حد.
/// An organized field grid: at least 3 fields per line to minimize vertical height.
///
/// ── بلا مربعات فاصلة: لا إطار حول الشبكة ولا خط حول أي حقل؛ التباعد الثابت هو الفاصل
///    الوحيد، والمجموعة تُعرَّف بشريط عنوان ذهبي نحيل فقط.
/// ── No separator boxes: no frame around the grid and no rule around any field. Fixed
///    spacing is the only separator, and a group is marked only by its slim gold band.
class SalesInfoGrid extends StatelessWidget {
  final List<SalesInfoItem> items;

  /// عدد الأعمدة: 3 على الأقل افتراضياً لتقليل مساحة الارتفاع.
  /// Column count: at least 3 by default to save vertical space.
  final int columns;

  const SalesInfoGrid({super.key, required this.items, this.columns = 3});

  @override
  Widget build(BuildContext context) {
    // توزيع العناصر: العناصر الممتدة تأخذ سطراً كاملاً، والبقية تُجمع في أسطر بأعمدة.
    // Distribute: spanning items take a full line; the rest are grouped per line.
    final lines = <List<SalesInfoItem>>[];
    final bands = <String?>[]; // عنوان المجموعة لصاحب كل سطر
    var pending = <SalesInfoItem>[];
    String? pendingBand;
    String? currentSection;

    void flush() {
      if (pending.isEmpty) return;
      lines.add(pending);
      bands.add(pendingBand);
      pending = <SalesInfoItem>[];
      pendingBand = null;
    }

    for (final item in items) {
      // مجموعة جديدة: تقفل السطر الجاري وتحمل شريط عنوانها للسطر التالي
      // A new group closes the running line and hands its caption to the next one.
      if (item.section != null && item.section != currentSection) {
        flush();
        currentSection = item.section;
        pendingBand = item.section;
      }

      if (item.span) {
        flush();
        lines.add(<SalesInfoItem>[item]);
        bands.add(item.section ?? pendingBand);
        pendingBand = null;
        currentSection = null;
        continue;
      }

      // سطر جديد مفروض: يقفل السطر الجاري قبل إضافة الحقل
      // A forced new row: close the running row before adding the field.
      if (item.startsRow) flush();

      pending.add(item);
      if (pending.length >= columns) flush();
    }
    flush();

    final children = <Widget>[];
    for (var i = 0; i < lines.length; i++) {
      if (i > 0) children.add(const SizedBox(height: 4));
      final band = bands[i];
      if (band != null) {
        if (i > 0) children.add(const SizedBox(height: 3));
        children.add(_band(band));
        children.add(const SizedBox(height: 3));
      }
      final line = lines[i];
      children.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var c = 0; c < line.length; c++) ...[
              if (c > 0) const SizedBox(width: 8),
              Expanded(flex: line[c].flex, child: _field(line[c])),
            ],
          ],
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }

  /// بطاقة عنوان المجموعة — خلفية فاتحة (لون التطبيق الثانوي الفاتح) خلف النص فقط، بمحاذاة البداية.
  /// The group's title chip — a LIGHT ground (the app's soft secondary tint) behind the text
  /// only, aligned to the leading (right under RTL) edge.
  Widget _band(String title) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        color: AppColors.primary.withValues(alpha: 0.08),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.6),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
            height: 1.2,
          ),
        ),
      ),
    );
  }

  Widget _field(SalesInfoItem item) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // التسمية تلتف بلا قصّ بدل نقط الحذف — لا تُقطع الكلمة العربية
        // The caption wraps instead of ellipsizing — an Arabic word is never sliced off.
        Text(
          item.label,
          softWrap: true,
          style: const TextStyle(
            fontSize: 10,
            color: AppColors.textMuted,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        // النص الطويل (البيان) يلتف بحجمه الطبيعي؛ القيم القصيرة تتقلّص بلا قصّ.
        // Long free text (the note) wraps at full size; short values shrink without clipping.
        if (item.wrap)
          Text(
            item.value.isEmpty ? '—' : item.value,
            softWrap: true,
            style: TextStyle(
              fontSize: 12,
              height: 1.4,
              fontWeight: item.emphasize ? FontWeight.bold : FontWeight.w700,
              color: item.emphasize ? AppColors.primary : AppColors.textPrimary,
            ),
          )
        else
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              item.value.isEmpty ? '—' : item.value,
              maxLines: 1,
              style: TextStyle(
                fontSize: 12,
                height: 1.2,
                fontWeight: item.emphasize ? FontWeight.bold : FontWeight.w700,
                color: item.emphasize ? AppColors.primary : AppColors.textPrimary,
              ),
            ),
          ),
      ],
    );
  }
}

/// كتلة الخلاصة المالية: تعرض جميع الحقول في صف وسطر واحد مضغوط مع إبراز الصافي.
/// The financial totals: all figures in a single compact row.
///
/// ── بلا مربعات: لا إطار حول الكتلة ولا صندوق حول الرقم المميز؛ خطان شعرّيان يفتحان
///    الشريط ويغلقانه، والرقم المهم يتميّز بلونه وخط أساس تحته.
/// ── No boxes: neither a frame around the block nor a box around the highlighted figure.
///    Two hairlines open and close the strip, and a key number is marked by its colour and
///    a baseline rule — identical to the PDF totals strip.
class SalesTotalsGrid extends StatelessWidget {
  /// القيم: الإجمالي / الخصم / الصافي / المدفوع / المتبقي…
  final List<SalesInfoItem> items;

  /// القيمة المميزة (الصافي) في حال تم تمريرها منفصلة.
  final SalesInfoItem? highlight;

  const SalesTotalsGrid({super.key, required this.items, this.highlight});

  @override
  Widget build(BuildContext context) {
    final all = <SalesInfoItem>[
      ...items,
      if (highlight != null) highlight!,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 1, thickness: 0.6, color: AppColors.border),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < all.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: _cell(all[i], isHighlight: all[i] == highlight)),
              ],
            ],
          ),
        ),
        const Divider(height: 1, thickness: 0.6, color: AppColors.border),
      ],
    );
  }

  Widget _cell(SalesInfoItem item, {bool isHighlight = false}) {
    final emphasized = isHighlight || item.emphasize;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            item.label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: isHighlight ? FontWeight.bold : FontWeight.w600,
              color: isHighlight ? AppColors.primary : AppColors.textMuted,
            ),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            item.value.isEmpty ? '—' : item.value,
            maxLines: 1,
            style: TextStyle(
              fontSize: isHighlight ? 13.5 : 12,
              fontWeight: FontWeight.bold,
              color: emphasized ? AppColors.primary : AppColors.textPrimary,
            ),
          ),
        ),
        // خط الأساس بدل المربع القديم — تمييز بلا إطار
        // The baseline rule replaces the old box — emphasis without a frame.
        if (isHighlight)
          Container(
            width: 34,
            height: 1,
            margin: const EdgeInsets.only(top: 2),
            color: AppColors.primary,
          ),
      ],
    );
  }
}
