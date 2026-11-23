import '../../data/models/finance_parse.dart';
import '../../data/models/journal_entry_model.dart';
import '../../data/models/voucher_model.dart';
import '../../data/repositories/finance_repository.dart';

/// نموذج حقول مستندات القسم — مصدر واحد تقرأه الشاشة وPDF وExcel معاً
/// The finance documents' field model: ONE source read by the screen, the PDF and the Excel.
///
/// ── الشاشة والطباعة لا يفترقان في التصميم: كلٌّ يرسم نفس الحقول ونفس الترتيب.
/// ── Screen and printout no longer diverge by design: both draw the same fields in the same
///    order.
///
/// ── قواعد التنسيق المعتمدة (2026-11-22):
///    • لا عناوين أقسام إطلاقاً: الحقول تُعرض مباشرة، والفاصل الوحيد خط شعرّي رقيق.
///    • لا حقول «الحالة» ولا «نوع القيد» ولا «نوع السند» — حُذفت من كل المخرجات.
///    • خلاصة المبلغ سطر واحد: «إجمالي القيد/السند» وجانبه نص المبلغ كتابةً، لا غير.
///    • ثلاثة حقول في الصف على الأقل، عنوان الحقل أصغر وأبهت من قيمته، والبيان صف ممدود.
///    • النص من اليمين إلى اليسار في الشاشة والطباعة معاً.
/// ── The house rules this model enforces (2026-11-22):
///    • No section headings at all: fields are shown directly, separated only by a hairline.
///    • The State / Entry type / Voucher type fields are deleted from every output.
///    • The money summary is one line: the document's total with the amount in words beside it.
///    • At least three fields per row, a caption smaller and lighter than its value, and the
///      description on its own stretched line.
///    • Right-to-left on screen and in print alike.

/// درجة إبراز الحقل / how strongly a field is drawn.
enum FinanceFieldStyle { plain, key, accent }

/// حقل واحد: عنوان صغير أبهت فوق قيمة أوضح — لا يختلطان.
/// One field: a small muted caption above a clearer value — the two never look alike.
class FinanceDocField {
  const FinanceDocField(
    this.label,
    this.value, {
    this.style = FinanceFieldStyle.plain,
    this.flex = 1,
    this.fullLine = false,
  });

  /// حقل بارز (اسم الطرف أو الحساب) — أكبر وبمساحتين ليُقرأ بلا التفاف
  /// A prominent field (the party or account name) — larger and two units wide.
  const FinanceDocField.key(this.label, this.value)
    : style = FinanceFieldStyle.key,
      flex = 2,
      fullLine = false;

  /// رقم مالي مميّز باللون / a money figure picked out in colour.
  const FinanceDocField.amount(this.label, this.value)
    : style = FinanceFieldStyle.accent,
      flex = 1,
      fullLine = false;

  /// نص حر على سطر واحد يمتد على عرض الصف ويتناسب حجم خطه معه — البيان
  /// Free text on exactly one line across the row, font fitted to its width — the description.
  const FinanceDocField.line(this.label, this.value)
    : style = FinanceFieldStyle.plain,
      flex = 1,
      fullLine = true;

  final String label;
  final String value;
  final FinanceFieldStyle style;

  /// الوزن النسبي داخل الصف / relative width inside its row.
  final double flex;

  /// يمتد على صف وحده / takes a whole row.
  final bool fullLine;

  /// الحقل الفارغ لا يُطبع ولا يُعرض — ولا خانة «—» يتيمة في مستند رسمي
  /// An empty field is neither shown nor printed: an official sheet carries no lone dashes.
  bool get isEmpty => value.trim().isEmpty || value.trim() == '—';
}

/// الحقول المرئية وحدها، بترتيبها — الفارغ لا يشغل خانة
/// The visible fields only, in order — an empty one never holds a slot.
List<FinanceDocField> visibleFinanceFields(List<FinanceDocField> fields) =>
    fields.where((field) => !field.isEmpty).toList(growable: false);

/// خلاصة المبلغ: رقم واحد مع نصّه كتابةً — لا مجاميع مدينة ودائنة
/// The money summary: one figure with its words — no debit/credit totals.
///
/// ── القيد المتوازن مدينُه يساوي دائنُه، فعرض الاثنين تكرارٌ يستهلك سطراً ويزاحم النص.
/// ── A balanced entry has equal debits and credits, so showing both repeats one number and
///    crowds out the words.
class FinanceDocSummary {
  const FinanceDocSummary({
    required this.label,
    required this.value,
    required this.words,
  });

  final String label;
  final String value;
  final String words;
}

// ── قيد يومية / إقفال / مؤقت ────────────────────────────────────────────────────

/// نوع القيد كما يُقرأ: يومية مرحّلة، إقفال، أو مؤقت
/// The entry's kind as it reads: posted journal, closing, or temporary.
String financeEntryTitle(JournalEntrySummary entry) {
  if (!entry.isPosted) return 'قيد يومية مؤقت';
  if (entry.isClosing) return 'قيد إقفال';

  return 'قيد يومية';
}

/// عنوان المستند أعلى الورقة — رقم القيد فيه، فلا يُعاد داخل الحقول
/// The sheet's title: the entry number lives here, so no field repeats it.
String financeEntryDocumentTitle(JournalEntrySummary entry) =>
    '${financeEntryTitle(entry)} رقم ${entry.entryNo}';

/// شريط التعريف تحت العنوان: التاريخ والمصدر فقط — لا حالة ولا نوع
/// The identity strip under the title: date and source only — no state, no type.
List<(String, String)> financeEntryIdentity(JournalEntryDetail detail) => [
  ('التاريخ', financeDisplayDate(detail.summary.date)),
  if (detail.summary.sourceName.isNotEmpty)
    ('المصدر', detail.summary.sourceName),
];

/// حقول القيد قبل جدول السطور — بلا عناوين أقسام
/// The entry's fields before the lines table — with no section headings.
List<FinanceDocField> financeEntryFields(JournalEntryDetail detail) {
  final voucher = detail.summary.voucher;

  return [
    if (voucher != null)
      FinanceDocField.key(
        'السند المرتبط',
        financeVoucherLinkLabel(voucher.key),
      ),
    FinanceDocField.line('البيان', detail.summary.details),
  ];
}

/// خلاصة القيد: إجمالي القيد ونصّه كتابةً
/// The entry's summary: its total and the amount in words.
FinanceDocSummary financeEntrySummary(JournalEntryDetail detail) =>
    FinanceDocSummary(
      label: 'إجمالي القيد',
      value: financeNumber(detail.totals.debit),
      words: detail.amountWords,
    );

// ── سند قبض / صرف ───────────────────────────────────────────────────────────────

/// عنوان مستند السند — رقمه وسنته في العنوان لا في حقل
/// The voucher's title: its number and year belong to the heading, not to a field.
String financeVoucherDocumentTitle(VoucherSummary summary) =>
    '${summary.title} رقم ${summary.key.no}/${summary.key.year}';

/// السند كما يُشار إليه من القيد التابع له / a voucher as its entry refers to it
String financeVoucherLinkLabel(VoucherKey key) =>
    '${key.direction.label} ${key.no}/${key.year}';

/// شريط تعريف السند: التاريخ ورقم القيد فقط — لا نوع سند
/// The voucher's identity strip: date and ledger entry only — no voucher type.
List<(String, String)> financeVoucherIdentity(
  VoucherDetail detail,
  FinanceDocumentTemplate template,
) => [
  ('التاريخ', financeDisplayDate(detail.summary.date)),
  ('رقم القيد', '${detail.summary.entryNo}'),
];

/// حقول السند قبل جدول السطور — الطرف والشيك والبيان، بلا عناوين أقسام
/// The voucher's fields before its table — party, cheque and description, no section headings.
List<FinanceDocField> financeVoucherFields(
  VoucherDetail detail,
  FinanceDocumentTemplate template,
) {
  final summary = detail.summary;
  final entry = template == FinanceDocumentTemplate.entry;
  final isBank = summary.key.source == VoucherSource.bank;
  final receipt = summary.key.direction == VoucherDirection.receipt;
  final account =
      '${summary.accNo == null ? '' : '${summary.accNo} — '}'
      '${summary.accName}';
  final cashBox = detail.box?.accName ?? '';

  return [
    FinanceDocField.key(
      // قالب السند يخاطب المستلم بنفس صيغة السند المطبوع، وقالب القيد محاسبي
      // The voucher form addresses the payee in the printed wording; the entry form is a
      // ledger view, so it names the counter account instead.
      entry
          ? 'الحساب'
          : receipt
          ? 'استلمنا من'
          : 'صُرف إلى',
      account,
    ),
    if (summary.custNo != null)
      FinanceDocField('رقم العميل', '${summary.custNo}'),
    if (detail.telNo?.isNotEmpty ?? false)
      FinanceDocField('الهاتف', detail.telNo ?? ''),
    // اسم الصندوق/البنك يُعرض إن وُجد وحده — بلا خانة فارغة في المستند
    // The cash box or bank appears by name only when it exists — no empty field prints.
    if (cashBox.isNotEmpty)
      FinanceDocField(isBank ? 'البنك' : 'الصندوق', cashBox),
    if (summary.billNo != null)
      FinanceDocField('رقم الفاتورة', '${summary.billNo}'),
    if (isBank) ...[
      if ((summary.bankName ?? '').isNotEmpty)
        FinanceDocField('اسم البنك', summary.bankName ?? ''),
      if ((summary.cheqNo ?? '').isNotEmpty)
        FinanceDocField('رقم الشيك / الحوالة', summary.cheqNo ?? ''),
      FinanceDocField('تاريخ الشيك', financeDisplayDate(detail.cheqDate)),
      FinanceDocField(
        'نوع الشيك',
        detail.cheqType == 2 ? 'شيك' : 'حوالة / إشعار',
      ),
      if (detail.nameInCheq?.isNotEmpty ?? false)
        FinanceDocField('الاسم في الشيك', detail.nameInCheq ?? ''),
    ],
    FinanceDocField.line('البيان', summary.details),
  ];
}

/// خلاصة السند: إجماليه ونصّه كتابةً — وقالب القيد يسمّيه إجمالي القيد
/// The voucher's summary: its total and words — the entry template calls it the entry total.
FinanceDocSummary financeVoucherSummary(
  VoucherDetail detail,
  FinanceDocumentTemplate template,
) => FinanceDocSummary(
  label: template == FinanceDocumentTemplate.entry ? 'إجمالي القيد' : 'إجمالي السند',
  value: financeNumber(
    template == FinanceDocumentTemplate.entry
        ? detail.totals.debit
        : detail.summary.amount,
  ),
  words: detail.amountWords,
);

/// نص شريط التعريف كما يُطبع في سطر واحد («التاريخ: …   |   المصدر: …»)
/// The identity strip as one printed line, right-to-left.
String financeIdentityText(List<(String, String)> identity) => identity
    .where((row) => row.$2.trim().isNotEmpty && row.$2.trim() != '—')
    .map((row) => '${row.$1}: ${row.$2}')
    .join('   |   ');
