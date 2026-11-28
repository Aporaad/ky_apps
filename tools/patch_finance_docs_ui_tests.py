# -*- coding: utf-8 -*-
"""Updates the finance tests for the removed section titles and the one-line summary."""
import io


def load(path):
    raw = io.open(path, encoding='utf-8', newline='').read()
    crlf = '\r\n' in raw
    return raw.replace('\r\n', '\n'), crlf


def save(path, text, crlf):
    out = text.replace('\n', '\r\n') if crlf else text
    io.open(path, 'w', encoding='utf-8', newline='').write(out)


MODELS = 'test/features/finance/finance_models_test.dart'
text, crlf = load(MODELS)

marker = "  group('finance document fields', () {"
if marker not in text:
    raise SystemExit('group marker missing')
head = text.split(marker, 1)[0]

new_group = u"""  group('finance document fields', () {
    test('the entry has no state or type field and its money is one line', () {
      final detail = JournalEntryDetail.fromJson(entryFixture());
      final fields = financeEntryFields(detail);
      final labels = fields.map((field) => field.label).toList();

      // الحقول المحذوفة نهائياً: الحالة ونوع القيد/السند
      expect(labels, isNot(contains('الحالة')));
      expect(labels, isNot(contains('نوع القيد')));
      expect(labels, isNot(contains('نوع السند')));
      // وحقول حُذفت سابقاً ولا تعود
      expect(labels, isNot(contains('عدد السطور')));
      expect(labels, isNot(contains('عدد الحسابات')));
      expect(labels, isNot(contains('الفرع')));
      expect(labels, isNot(contains('التاريخ')));
      expect(labels, isNot(contains('المصدر')));
      // البيان صف وحيد ممدود على عرض المستند
      expect(labels, contains('البيان'));
      expect(fields.last.fullLine, isTrue);

      // الخلاصة سطر واحد: إجمالي القيد لا مجاميع مدينة ودائنة
      final summary = financeEntrySummary(detail);
      expect(summary.label, 'إجمالي القيد');
      expect(summary.value, financeNumber(detail.totals.debit));
      expect(summary.words, detail.amountWords);

      // شريط التعريف: التاريخ والمصدر فقط — لا حالة
      final identity = financeEntryIdentity(detail).map((row) => row.$1);
      expect(identity, contains('التاريخ'));
      expect(identity, contains('المصدر'));
      expect(identity, isNot(contains('الحالة')));
    });

    test('the voucher names its party by template and keeps no type field', () {
      final detail = VoucherDetail.fromJson(voucherFixture());
      final voucherLabels = financeVoucherFields(
        detail,
        FinanceDocumentTemplate.voucher,
      ).map((field) => field.label);

      expect(
        voucherLabels,
        contains(
          detail.summary.key.direction == VoucherDirection.receipt
              ? 'استلمنا من'
              : 'صُرف إلى',
        ),
      );
      expect(voucherLabels, contains('البيان'));
      expect(voucherLabels, isNot(contains('نوع السند')));
      expect(voucherLabels, isNot(contains('الحالة')));
      expect(voucherLabels, isNot(contains('عدد الحسابات')));

      // قالب القيد محاسبي: الحساب المقابل لا صيغة المستلم
      final ledgerLabels = financeVoucherFields(
        detail,
        FinanceDocumentTemplate.entry,
      ).map((field) => field.label);
      expect(ledgerLabels, contains('الحساب'));
      expect(ledgerLabels, isNot(contains('صُرف إلى')));

      // خلاصة واحدة لكل قالب، ونصّها كتابةً
      final voucherSummary = financeVoucherSummary(
        detail,
        FinanceDocumentTemplate.voucher,
      );
      expect(voucherSummary.label, 'إجمالي السند');
      expect(voucherSummary.value, financeNumber(detail.summary.amount));
      expect(
        financeVoucherSummary(detail, FinanceDocumentTemplate.entry).label,
        'إجمالي القيد',
      );

      // سطر تعريف السند يحمل رقم القيد ولا يحمل نوع السند
      final identity = financeVoucherIdentity(
        detail,
        FinanceDocumentTemplate.voucher,
      ).map((row) => row.$1);
      expect(identity, contains('رقم القيد'));
      expect(identity, isNot(contains('نوع السند')));
    });

    test('empty fields vanish instead of printing dashes', () {
      const blank = FinanceDocField('الهاتف', '');
      const dash = FinanceDocField('المصدر', '—');
      expect(blank.isEmpty, isTrue);
      expect(dash.isEmpty, isTrue);
      expect(const FinanceDocField('البيان', '   ').isEmpty, isTrue);
      expect(visibleFinanceFields([blank, dash]), isEmpty);
      expect(const FinanceDocField('المبلغ', '150').isEmpty, isFalse);
      expect(
        visibleFinanceFields([blank, const FinanceDocField('المبلغ', '150')]),
        hasLength(1),
      );
    });

    test('titles never repeat the number that belongs to the heading', () {
      final entry = JournalEntryDetail.fromJson(entryFixture());
      expect(
        financeEntryDocumentTitle(entry.summary),
        startsWith('قيد يومية رقم '),
      );
      expect(financeEntryTitle(entry.summary), 'قيد يومية');

      final voucher = VoucherDetail.fromJson(voucherFixture());
      expect(
        financeVoucherDocumentTitle(voucher.summary),
        allOf(startsWith('سند'), contains('رقم ')),
      );
      // السند كما يُشار إليه من قيده: نوعه برقمه وسنته
      expect(
        financeVoucherLinkLabel(voucher.summary.key),
        contains('/${voucher.summary.key.year}'),
      );
    });
  });
}
"""

save(MODELS, head + new_group, crlf)
print('models test rewritten')

SCREENS = 'test/features/finance/finance_screens_test.dart'
text, crlf = load(SCREENS)

# 1) the voucher fixture gains its audit row so the audit requirement is provable
old_fixture = """  'entry': {
    'entry_no': 1260000432,"""
new_fixture = """  'audit': {'created_by_name': 'موظف', 'created_on': '2026-11-18 09:00'},
  'entry': {
    'entry_no': 1260000432,"""
if old_fixture not in text:
    raise SystemExit('voucher fixture anchor missing')
text = text.replace(old_fixture, new_fixture, 1)

# 2) entry view expectations
old_entry = """      expect(find.text('قيد يومية'), findsWidgets);
      expect(find.textContaining('مئتان وخمسون'), findsOneWidget);
      expect(find.textContaining('أُنشئ بواسطة'), findsOneWidget);
      // الأقسام بلا مربعات، والمبلغ وتفقيطه في قسم واحد بعد الجدول
      // Box-free sections, with the figures and their words merged into one section.
      expect(find.text('بيانات القيد'), findsOneWidget);
      expect(find.text('المبلغ والتفقيط'), findsOneWidget);
      expect(find.text('إجمالي المدين'), findsOneWidget);
      expect(find.text('إجمالي الدائن'), findsOneWidget);
      expect(find.text('المبلغ كتابةً'), findsOneWidget);
      // حقول محذوفة من المستندات كلها: الفرع، عدد السطور، عدد الحسابات، متوازن
      // Fields deleted from every finance document: branch, line count, account count, balanced.
      // «الفرع» يقارن نصاً كاملاً، لأن عمود «البيان الفرعي» في الجدول يحوي الحروف نفسها.
      expect(find.textContaining('متوازن'), findsNothing);
      expect(find.text('الفرع'), findsNothing);
      expect(find.textContaining('عدد السطور'), findsNothing);
      expect(find.textContaining('عدد الحسابات'), findsNothing);
      // البيان صف واحد له وحده، وشريط التعريف يحمل التاريخ والحالة والمصدر
      // The description owns one row; the identity strip carries date, state and source.
      expect(find.text('البيان'), findsOneWidget);
      expect(find.textContaining('التاريخ'), findsOneWidget);"""

new_entry = """      expect(find.textContaining('قيد يومية'), findsWidgets);
      expect(find.textContaining('مئتان وخمسون'), findsOneWidget);
      expect(find.textContaining('أُنشئ بواسطة'), findsOneWidget);
      // لا عناوين أقسام ولا حقول حالة/نوع في أي مستند
      // No section headings and no state/type fields in any document.
      expect(find.text('بيانات القيد'), findsNothing);
      expect(find.text('المبلغ والتفقيط'), findsNothing);
      expect(find.text('الحالة'), findsNothing);
      expect(find.text('نوع القيد'), findsNothing);
      expect(find.text('نوع السند'), findsNothing);
      // الخلاصة سطر واحد: إجمالي القيد ونصّه كتابةً فقط
      // One summary line: the entry total and its words, nothing else.
      expect(find.textContaining('إجمالي القيد'), findsOneWidget);
      expect(find.textContaining('إجمالي المدين'), findsNothing);
      expect(find.textContaining('إجمالي الدائن'), findsNothing);
      expect(find.text('المبلغ كتابةً'), findsNothing);
      // حقول محذوفة من المستندات كلها: الفرع، عدد السطور، عدد الحسابات، متوازن
      // Fields deleted from every finance document: branch, line count, account count, balanced.
      // «الفرع» يقارن نصاً كاملاً، لأن عمود «البيان الفرعي» في الجدول يحوي الحروف نفسها.
      expect(find.textContaining('متوازن'), findsNothing);
      expect(find.text('الفرع'), findsNothing);
      expect(find.textContaining('عدد السطور'), findsNothing);
      expect(find.textContaining('عدد الحسابات'), findsNothing);
      // البيان صف واحد له وحده، وشريط التعريف يحمل التاريخ والمصدر
      // The description owns one row; the identity strip carries date and source.
      expect(find.text('البيان'), findsOneWidget);
      expect(find.textContaining('التاريخ'), findsOneWidget);"""

if old_entry not in text:
    raise SystemExit('entry expectations anchor missing')
text = text.replace(old_entry, new_entry, 1)

# 3) voucher view expectations
old_voucher = """      // الطرف والمبلغ والتفقيط: ثلاثة أقسام بلا أي مربع حول حقل
      expect(find.text('الطرف'), findsOneWidget);
      expect(find.text('استلمنا من'), findsOneWidget);
      expect(find.text('المبلغ والتفقيط'), findsOneWidget);
      expect(find.text('المبلغ كتابةً'), findsOneWidget);
      expect(find.textContaining('خمسمائة ريال يمني فقط'), findsOneWidget);
      // البيان صف له وحده، والصندوق باسمه لا برقمه
      expect(find.text('البيان'), findsOneWidget);
      expect(find.text('قبض دفعة'), findsWidgets);
      expect(find.text('الصندوق'), findsOneWidget);
      expect(find.text('الصندوق الرئيسي'), findsOneWidget);
      // الحقول المحذوفة لا تظهر في قالب السند أيضاً
      expect(find.text('الفرع'), findsNothing);
      expect(find.textContaining('عدد الحسابات'), findsNothing);
      expect(find.textContaining('متوازن'), findsNothing);
      // شريط التعريف يحمل رقم القيد بدل تكراره داخل الحقول
      expect(find.textContaining('رقم القيد'), findsOneWidget);"""

new_voucher = """      // الطرف والمبلغ مباشرة: لا عناوين أقسام ولا مربعات
      // Party and money shown directly: no section headings, no boxes.
      expect(find.text('الطرف'), findsNothing);
      expect(find.text('المبلغ والتفقيط'), findsNothing);
      expect(find.text('نوع السند'), findsNothing);
      expect(find.text('استلمنا من'), findsOneWidget);
      expect(find.textContaining('إجمالي السند'), findsOneWidget);
      expect(find.text('المبلغ كتابةً'), findsNothing);
      expect(find.textContaining('خمسمائة ريال يمني فقط'), findsOneWidget);
      // البيان صف له وحده، والصندوق باسمه لا برقمه
      expect(find.text('البيان'), findsOneWidget);
      expect(find.text('قبض دفعة'), findsWidgets);
      expect(find.text('الصندوق'), findsOneWidget);
      expect(find.text('الصندوق الرئيسي'), findsOneWidget);
      // الحقول المحذوفة لا تظهر في قالب السند أيضاً
      expect(find.text('الفرع'), findsNothing);
      expect(find.textContaining('عدد الحسابات'), findsNothing);
      expect(find.textContaining('متوازن'), findsNothing);
      // شريط التعريف يحمل رقم القيد بدل تكراره داخل الحقول
      expect(find.textContaining('رقم القيد'), findsOneWidget);
      // سطر التدقيق في نهاية السند قبل التذييل
      expect(find.textContaining('أُنشئ بواسطة'), findsOneWidget);"""

if old_voucher not in text:
    raise SystemExit('voucher expectations anchor missing')
text = text.replace(old_voucher, new_voucher, 1)

# 4) template switch expectation
old_switch = """      expect(find.text('استلمنا من'), findsNothing);
      expect(find.textContaining('إجمالي المدين'), findsOneWidget);"""
new_switch = """      expect(find.text('استلمنا من'), findsNothing);
      expect(find.textContaining('إجمالي القيد'), findsOneWidget);
      expect(find.textContaining('إجمالي المدين'), findsNothing);"""
if old_switch not in text:
    raise SystemExit('switch anchor missing')
text = text.replace(old_switch, new_switch, 1)

save(SCREENS, text, crlf)
print('screens test updated')
