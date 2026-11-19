import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/report_print_identity.dart';
import '../../data/models/finance_parse.dart';
import '../../data/models/journal_entry_model.dart';
import '../utils/finance_format.dart';

/// شبكة هوية المستند على الشاشة: ثلاثة حقول في الصف (أربعة على العريض)، كلٌّ
/// «عنوان: قيمة» في سطر واحد وبلا مربعات فاصلة — نفس ما يطبعه ال PDF.
/// The document's identity grid on screen: three fields per row (four when wide), each a single
/// «label: value» line with no boxes between them — exactly what the PDF prints.
///
/// ── الحد الأدنى ثلاثة حقول في الصف دائماً: الورقة قابلة للتكبير، والصف الواحد يقطع
///    ارتفاع البطاقة إلى نصف ما كانت عليه حين كان كل حقل في مربع من سطرين، ويبقى
///    تحت الكتلة خط شعرّي واحد بدل الإطار الذي كان يحيط بكل قيمة.
/// ── Never fewer than three per row: the sheet is zoomable, and one line per field halves the
///    height the boxed two-line cells used to cost. One hairline closes the block instead of a
///    frame around every value.
class FinanceInfoGrid extends StatelessWidget {
  final List<(String, String)> fields;
  const FinanceInfoGrid({super.key, required this.fields});

  @override
  Widget build(BuildContext context) {
    if (fields.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 600.0;
        final perRow = width >= 760 ? 4 : 3;
        final label = TextStyle(
          fontSize: 10,
          color: AppColors.textMuted,
        );
        final value = TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Table(
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              columnWidths: {
                for (var column = 0; column < perRow; column++)
                  column: const FlexColumnWidth(1),
              },
              children: [
                for (var start = 0; start < fields.length; start += perRow)
                  TableRow(
                    children: [
                      // خانات فارغة تُبقي الصف الأخير على نفس تقسيم ما قبله
                      // Empty slots keep a short last row on the same column breaks.
                      for (var column = 0; column < perRow; column++)
                        _cell(
                          start + column < fields.length
                              ? fields[start + column]
                              : null,
                          label,
                          value,
                        ),
                    ],
                  ),
              ],
            ),
            // الخط الشعري الوحيد يغلق الكتلة قبل الجدول — بلا مربعات حول الحقول
            // One rule closes the block before the table; no boxes around the fields.
            const Divider(height: 8, thickness: 0.4, color: AppColors.border),
          ],
        );
      },
    );
  }

  Widget _cell((String, String)? field, TextStyle label, TextStyle value) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        child: field == null
            ? const SizedBox.shrink()
            : Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '${field.$1}: ', style: label),
                    TextSpan(
                      text: field.$2.trim().isEmpty ? '—' : field.$2,
                      style: value,
                    ),
                  ],
                ),
                softWrap: true,
              ),
      );
}

/// شريط المجاميع: مدين ودائن والفرق — أخضر عند التوازن وأحمر عند الانحراف
/// The totals strip: debit, credit and the difference — green when balanced, red when not.
class FinanceTotalsStrip extends StatelessWidget {
  final double debit;
  final double credit;
  final String debitLabel;
  final String creditLabel;
  const FinanceTotalsStrip({
    super.key,
    required this.debit,
    required this.credit,
    this.debitLabel = 'إجمالي المدين',
    this.creditLabel = 'إجمالي الدائن',
  });

  @override
  Widget build(BuildContext context) {
    final difference = financeRound(debit - credit);
    final balanced = difference.abs() <= 0.01;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color:
            balanced
                ? AppColors.success.withValues(alpha: .08)
                : AppColors.error.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color:
              balanced
                  ? AppColors.success.withValues(alpha: .25)
                  : AppColors.error.withValues(alpha: .25),
        ),
      ),
      child: Wrap(
        spacing: 18,
        runSpacing: 6,
        children: [
          _value(debitLabel, financeNumber(debit)),
          _value(creditLabel, financeNumber(credit)),
          _value(
            balanced ? 'متوازن' : 'الفرق',
            balanced ? 'نعم' : financeNumber(difference),
            color: balanced ? AppColors.success : AppColors.error,
          ),
        ],
      ),
    );
  }

  Widget _value(String label, String value, {Color? color}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        '$label: ',
        style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
      ),
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: color ?? AppColors.textPrimary,
            ),
          ),
        ),
      ),
    ],
  );
}

/// صندوق التفقيط على الشاشة — النص يلتف كاملاً بلا اقتصاص
/// The amount-in-words box on screen — the text wraps fully, never clipped.
class FinanceWordsBox extends StatelessWidget {
  final String words;
  final String label;
  const FinanceWordsBox({
    super.key,
    required this.words,
    this.label = 'المبلغ كتابةً',
  });

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: AppColors.surfaceSubtle,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 10, color: AppColors.textMuted),
        ),
        const SizedBox(height: 2),
        Text(
          words.trim().isEmpty ? '—' : words,
          softWrap: true,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
            height: 1.5,
          ),
        ),
      ],
    ),
  );
}

/// سطر التدقيق: من أنشأ ومن عدّل، بنفس صيغة الطباعة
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
      style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
    );
  }
}

/// عنوان المستند داخل الورقة: نص متوسط بعرض كامل تحت الترويسة
/// The document title inside the sheet: a centred full-width line under the letterhead.
class FinanceDocumentTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  const FinanceDocumentTitle(this.title, {super.key, this.subtitle});

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        title,
        textAlign: TextAlign.center,
        softWrap: true,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: AppColors.textPrimary,
        ),
      ),
      if (subtitle != null && subtitle!.isNotEmpty) ...[
        const SizedBox(height: 2),
        Text(
          subtitle!,
          textAlign: TextAlign.center,
          softWrap: true,
          style: TextStyle(fontSize: 11, color: AppColors.textMuted),
        ),
      ],
    ],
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
