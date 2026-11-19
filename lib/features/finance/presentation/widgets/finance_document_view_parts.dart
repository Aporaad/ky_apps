import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/report_print_identity.dart';
import '../../data/models/journal_entry_model.dart';
import '../utils/finance_document_fields.dart';
import '../utils/finance_format.dart';

/// أجزاء عرض المستند على الشاشة (قيد/سند) — بنفس أقسام وحقول ما يطبعه ال PDF
/// The on-screen document parts (entry/voucher): the same sections and fields the PDF prints.
///
/// ── لا مربعات فاصلة: المجموعة تُعرَّف بشريط عنوان ذهبي حول نصه فقط، والحقول ثلاثة في
///    الصف فأكثر، عنوانها أصغر وأبهت من قيمتها، والبيان والتفقيط سطر واحد يتمدّد عليهما
///    ويتناسب خطّه مع عرضه فلا تُقطع حروف. اتجاه الكل من اليمين إلى اليسار.
/// ── No separator boxes: a group is marked by a gold band behind its title text only, fields
///    run three-or-more per row with a caption smaller and lighter than its value, and the
///    description and the amount in words take a single stretched line whose size adapts, so
///    no Arabic glyph is ever cut. Everything reads right-to-left.

/// عنوان المجموعة الذهبي — نفس لون ترويسة الجدول ونفس قياسه في الطباعة
/// The section's gold caption band — the table-header colour, sized like the printed one.
const Color _bandColor = Color(0xFFD4A853);

/// عنوان الحقل: أصغر وأبهت من قيمته، فلا يُخلط بينهما
/// The field caption: smaller and lighter than its value, so the two never blur together.
const TextStyle _labelStyle = TextStyle(
  fontSize: 9.5,
  height: 1.2,
  color: AppColors.textMuted,
);

/// شريط تعريف المستند تحت عنوانه: «التاريخ: …   |   الحالة: …» في سطر واحد
/// The identity strip under the document title: one right-aligned line of «label: value».
///
/// ── هذه الحقول لا تُكرر داخل الأقسام: الرقم في عنوان الورقة والتاريخ والحالة هنا.
/// ── These are never repeated in the sections: the number is in the sheet title and the date
///    and state are here.
class FinanceIdentityLine extends StatelessWidget {
  final List<(String, String)> identity;
  const FinanceIdentityLine({super.key, required this.identity});

  @override
  Widget build(BuildContext context) {
    final visible = identity
        .where((row) => row.$2.trim().isNotEmpty && row.$2.trim() != '—')
        .toList(growable: false);
    if (visible.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text.rich(
        TextSpan(
          children: [
            for (final (index, row) in visible.indexed) ...[
              if (index > 0)
                const TextSpan(
                  text: '   |   ',
                  style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
              TextSpan(
                text: '${row.$1}: ',
                style: const TextStyle(
                  fontSize: 10.5,
                  color: AppColors.textMuted,
                ),
              ),
              TextSpan(
                text: row.$2,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ],
        ),
        textAlign: TextAlign.end,
        softWrap: true,
      ),
    );
  }
}

/// شبكة أقسام المستند: شريط عنوان لكل مجموعة ثم حقولها، بلا أي مربع
/// The document's section grid: a caption band per group and its fields — no boxes at all.
class FinanceSectionGrid extends StatelessWidget {
  final List<FinanceDocSection> sections;
  const FinanceSectionGrid({super.key, required this.sections});

  @override
  Widget build(BuildContext context) {
    final visible = sections.where((s) => s.isVisible).toList(growable: false);
    if (visible.isEmpty) return const SizedBox.shrink();

    final children = <Widget>[];
    for (final (index, section) in visible.indexed) {
      if (index > 0) children.add(const SizedBox(height: 6));
      children.add(_band(section.title));
      children.add(const SizedBox(height: 3));
      children.addAll(_rows(context, section.visibleFields));
    }

    // خط شعرّي واحد يغلق الكتلة — هو الفاصل الوحيد بدل المربعات
    // One hairline closes the block: it is the only separator, instead of boxes.
    children.add(
      const Padding(
        padding: EdgeInsets.only(top: 6),
        child: Divider(height: 1, thickness: 0.4, color: AppColors.border),
      ),
    );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }

  Widget _band(String title) => Align(
    alignment: AlignmentDirectional.centerStart, // أقصى اليمين تحت RTL
    child: Container(
      color: _bandColor,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.6),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          color: Colors.black,
          height: 1.2,
        ),
      ),
    ),
  );

  /// ثلاثة حقول في الصف (أربعة على العريض)؛ الحقل الممتد يأخذ صفه وحده
  /// Three fields per row (four when wide); a full-line field takes a row of its own.
  List<Widget> _rows(BuildContext context, List<FinanceDocField> fields) {
    final width = MediaQuery.sizeOf(context).width;
    final perRow = width >= 760 ? 4 : 3;
    final rows = <Widget>[];
    var pending = <FinanceDocField>[];

    void flush() {
      if (pending.isEmpty) return;
      rows.add(_row(pending, perRow));
      pending = <FinanceDocField>[];
    }

    for (final field in fields) {
      if (field.fullLine) {
        flush();
        // صف واحد ممدود على عرض المستند كله — للبيان وللمبلغ كتابةً
        // One line stretched across the sheet — the description and the words.
        rows.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
            child: _field(field, stretch: true),
          ),
        );
        continue;
      }
      pending.add(field);
      if (pending.length == perRow) flush();
    }
    flush();

    return rows;
  }

  Widget _row(List<FinanceDocField> fields, int perRow) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2.5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, field) in fields.indexed) ...[
          if (index > 0) const SizedBox(width: 8),
          Expanded(flex: field.flex.round().clamp(1, 4), child: _field(field)),
        ],
        // خانات فارغة تُبقي الصف الأخير على نفس تقسيم ما قبله
        // Empty slots keep a short last row on the same column breaks as the others.
        for (var i = fields.length; i < perRow; i++) ...[
          const SizedBox(width: 8),
          const Expanded(child: SizedBox()),
        ],
      ],
    ),
  );

  Widget _field(FinanceDocField field, {bool stretch = false}) {
    final value = field.value.trim();
    final empty = value.isEmpty || value == '—';
    final text = Text(
      empty ? '—' : value,
      // سطر واحد بحجم يتناسب مع العرض عند `stretch` — بلا قصّ ولا التفاف
      // One line, sized to the width when stretched: never wrapped, never cut.
      maxLines: stretch || field.fullLine ? 1 : null,
      softWrap: !stretch && !field.fullLine,
      textAlign: TextAlign.end,
      style: _valueStyle(field),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(field.label, style: _labelStyle),
        const SizedBox(height: 1),
        if (field.fullLine)
          SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: text,
            ),
          )
        else
          text,
      ],
    );
  }

  // ألوان `AppColors` ديناميكية (تُقرأ من لوحة الألوان الحالية)، فلا تُبنى هذه ثابتة
  // AppColors are dynamic (read from the live palette), so these styles cannot be const.
  TextStyle _valueStyle(FinanceDocField field) => switch (field.style) {
    FinanceFieldStyle.key => TextStyle(
      fontSize: 13.5,
      fontWeight: FontWeight.w800,
      color: AppColors.textPrimary,
      height: 1.3,
    ),
    FinanceFieldStyle.accent => TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w800,
      color: AppColors.primary,
      height: 1.3,
    ),
    FinanceFieldStyle.plain => TextStyle(
      fontSize: 12.5,
      fontWeight: FontWeight.w700,
      color: AppColors.textPrimary,
      height: 1.3,
    ),
  };
}

/// سطر التدقيق: من أنشأ القيد ومن عدّل، بنفس صيغة الطباعة
/// The audit line: creator and last editor, in the same wording as the printout.
class FinanceAuditLine extends StatelessWidget {
  final FinanceAudit audit;
  const FinanceAuditLine({super.key, required this.audit});

  @override
  Widget build(BuildContext context) {
    final parts = <String>[
      if (audit.createdByName != null)
        'أُنشئ بواسطة: ${audit.createdByName}'
            '${audit.createdOn == null ? '' : ' — ${financeAuditStamp(audit.createdOn!)}'}',
      if (audit.updatedByName != null)
        'آخر تعديل: ${audit.updatedByName}'
            '${audit.updatedOn == null ? '' : ' — ${financeAuditStamp(audit.updatedOn!)}'}',
    ];

    return Text(
      parts.isEmpty ? '—' : parts.join('    |    '),
      softWrap: true,
      textAlign: TextAlign.end,
      style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
    );
  }
}

/// عنوان المستند داخل الورقة: نص بالعقدة تحت الترويسة
/// The document title inside the sheet: a centred line under the letterhead.
class FinanceDocumentTitle extends StatelessWidget {
  final String title;
  const FinanceDocumentTitle(this.title, {super.key});

  @override
  Widget build(BuildContext context) => Text(
    title,
    textAlign: TextAlign.center,
    softWrap: true,
    style: TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w800,
      color: AppColors.textPrimary,
    ),
  );
}

/// خانات التوقيع على الشاشة — سطر ثم تسميته، بلا إشعار المراجعة (ذلك للكشوف لا للسندات)
/// On-screen signature slots — a rule then its caption, without the review notice (that belongs
/// to statements, not vouchers).
class FinanceSignatureSlots extends StatelessWidget {
  final List<String> labels;
  const FinanceSignatureSlots({
    super.key,
    this.labels = const ['توقيع المحاسب', 'توقيع أمين الصندوق', 'توقيع المدير'],
  });

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      for (final label in labels)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Divider(color: Color(0xFF6B7280), thickness: 0.6),
                const SizedBox(height: 4),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  softWrap: true,
                  style: const TextStyle(fontSize: 10.5, color: Colors.black87),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

/// سطر الإصدار: التوقيت ونسبة الطبع للمستخدم الحالي — نفس صيغة PDF حرفياً
/// The issue line: timestamp and the printing user — byte-for-byte the PDF wording.
class FinanceIssueLine extends StatelessWidget {
  const FinanceIssueLine({super.key});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final stamp =
        '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/'
        '${now.year} ${now.hour.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}';
    final printedBy = ReportPrintIdentity.printedBy;

    return Text(
      printedBy == null
          ? 'توقيت الإصدار: $stamp'
          : 'توقيت الإصدار: $stamp    بواسطة: $printedBy',
      textAlign: TextAlign.center,
      softWrap: true,
      style: TextStyle(fontSize: 9, color: AppColors.textMuted),
    );
  }
}
