import '../../data/models/finance_parse.dart';
import '../../data/models/journal_entry_model.dart';
import '../../data/models/voucher_model.dart';
import '../../data/repositories/finance_repository.dart';

/// نموذج حقول مستندات القسم — مصدر واحد تقرأه الشاشة وPDF وExcel معاً
/// The finance documents' field model: ONE source read by the screen, the PDF and the Excel.
///
/// ── الشاشة والطباعة لا يفترقان في التصميم: كلٌّ يرسم نفس الأقسام ونفس الحقول بنفس
///    الترتيب، فإضافة حقل هنا تظهر في المستندَين معاً ولا تُنسى في أحدهما.
/// ── Screen and printout no longer diverge by design: both draw the same sections, the same
///    fields and the same order, so a field added here appears in both documents at once.
///
/// ── قواعد التنسيق المعتمدة لهذا القسم (وكذلك في قوالب الفواتير):
///    ثلاثة حقول في الصف على الأقل، عنوان الحقل أصغر وأبهت من قيمته، لا مربعات فاصلة،
///    البيان والمبلغ كتابةً سطر واحد يتمدّد عليهما ويتناسب خطّه مع العرض، النص من اليمين
///    لليسار، ولا حقول «الفرع» و«عدد السطور» و«عدد الحسابات» و«متوازن».
/// ── The house layout rules this section follows (identical to the invoice templates): at
///    least three fields per row, a caption smaller and lighter than its value, no separator
///    boxes, the description and the amount-in-words on one stretched self-sizing line,
///    right-to-left text, and no Branch / Line-count / Account-count / Balanced fields.

/// درجة إبراز الحقل / how strongly a field is drawn.
enum FinanceFieldStyle { plain, key, accent }

/// حقل واحد: عنوان صغير أبهت فوق قيمة أوضح.
/// One field: a small, muted caption above a clearer value — the two never look alike.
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

  /// نص حر على سطر واحد يمتد على عرض الصف ويتناسب حجم خطه معه — البيان والتفقيط
  /// Free text on exactly one line: it stretches across the row and its font adapts to fit —
  /// used for the description and the amount in words.
  const FinanceDocField.line(this.label, this.value)
    : style = FinanceFieldStyle.plain,
      flex = 1,
      fullLine = true;

  final String label;
  final String value;
  final FinanceFieldStyle style;

  /// الوزن النسبي داخل الصف / relative width inside its row.
  final double flex;

  /// يمتد على صف وحده بخط متناسب مع العرض / takes a whole row, font fitted to its width.
  final bool fullLine;

  /// الحقل الفارغ لا يُطبع ولا يُعرض — ولا خانة «—» يتيمة في مستند رسمي
  /// An empty field is neither shown nor printed: an official sheet carries no lone dashes.
  bool get isEmpty => value.trim().isEmpty || value.trim() == '—';
}

/// مجموعة حقول بعنوان — العنوان يميّز الكتلة بلا أي مربع
/// A titled group of fields. The title marks the block; no box frames it.
class FinanceDocSection {
  const FinanceDocSection(this.title, this.fields);

  final String title;
  final List<FinanceDocField> fields;

  List<FinanceDocField> get visibleFields =>
      fields.where((field) => !field.isEmpty).toList(growable: false);

  /// قسم بلا حقول مرئية لا يظهر إطلاقاً / a section with nothing to show disappears.
  bool get isVisible => visibleFields.isNotEmpty;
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

/// شريط التعريف تحت العنوان (تاريخ وحالة ومصدر) — لا تُكرر هذه في الأقسام
/// The identity strip under the title (date, state, source). These are never repeated in the
/// sections below.
List<(String, String)> financeEntryIdentity(JournalEntryDetail detail) => [
  ('التاريخ', financeDisplayDate(detail.summary.date)),
  ('الحالة', detail.summary.isPosted ? 'مرحل' : 'مؤقت'),
  if (detail.summary.sourceName.isNotEmpty)
    ('المصدر', detail.summary.sourceName),
];

/// أقسام القيد قبل جدول السطور / the entry's sections before the lines table
List<FinanceDocSection> financeEntrySections(JournalEntryDetail detail) {
  final voucher = detail.summary.voucher;

  return [
    FinanceDocSection('بيانات القيد', [
      FinanceDocField(
        'نوع القيد',
        detail.summary.typeName.isEmpty
            ? financeEntryTitle(detail.summary)
            : detail.summary.typeName,
      ),
      if (voucher != null)
        FinanceDocField.key(
          'السند المرتبط',
          financeVoucherLinkLabel(voucher.key),
        ),
      FinanceDocField.line('البيان', detail.summary.details),
    ]),
  ];
}

/// قسم المبلغ: المجاميع والتفقيط في قسم واحد بعد الجدول
/// The money section — totals and amount in words together, after the table.
FinanceDocSection financeEntryAmountSection(JournalEntryDetail detail) =>
    FinanceDocSection('المبلغ والتفقيط', [
      FinanceDocField.amount(
        'إجمالي المدين',
        financeNumber(detail.totals.debit),
      ),
      FinanceDocField.amount(
        'إجمالي الدائن',
        financeNumber(detail.totals.credit),
      ),
      FinanceDocField.line('المبلغ كتابةً', detail.amountWords),
    ]);

// ── سند قبض / صرف ───────────────────────────────────────────────────────────────

/// عنوان مستند السند — رقمه وسنته في العنوان لا في حقل
/// The voucher's title: its number and year belong to the heading, not to a field.
String financeVoucherDocumentTitle(VoucherSummary summary) =>
    '${summary.title} رقم ${summary.key.no}/${summary.key.year}';

/// السند كما يُشار إليه من القيد التابع له / a voucher as its entry refers to it
String financeVoucherLinkLabel(VoucherKey key) =>
    '${key.direction.label} ${key.no}/${key.year}';

/// شريط تعريف السند: التاريخ ورقم القيد — لا تُكرر في الأقسام
/// The voucher's identity strip: date and ledger entry, never repeated below.
List<(String, String)> financeVoucherIdentity(
  VoucherDetail detail,
  FinanceDocumentTemplate template,
) => [
  ('التاريخ', financeDisplayDate(detail.summary.date)),
  ('رقم القيد', '${detail.summary.entryNo}'),
  if (template == FinanceDocumentTemplate.entry)
    ('نوع السند', detail.summary.title),
];

/// أقسام السند قبل جدول السطور / the voucher's sections before its table
List<FinanceDocSection> financeVoucherSections(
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
    FinanceDocSection(entry ? 'الحساب المقابل' : 'الطرف', [
      FinanceDocField.key(
        // قالب السند يخاطب المستلم بنفس صيغة السند المطبوع، وقالب القيد محاسبي
        // The voucher form addresses the payee in the printed wording; the entry form is a
        // ledger view, so it names the counter account instead.
        entry
            ? 'الحساب'
            : receipt
            ? 'استلمنا من'
            : 'صُرف إلى ',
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
      FinanceDocField.line('البيان', summary.details),
    ]),
    if (isBank)
      FinanceDocSection('الشيك / الحوالة', [
        FinanceDocField('البنك', summary.bankName ?? ''),
        FinanceDocField('رقم الشيك / الحوالة', summary.cheqNo ?? ''),
        FinanceDocField('تاريخ الشيك', financeDisplayDate(detail.cheqDate)),
        FinanceDocField(
          'نوع الشيك',
          detail.cheqType == 2 ? 'شيك' : 'حوالة / إشعار',
        ),
        if (detail.nameInCheq?.isNotEmpty ?? false)
          FinanceDocField('الاسم في الشيك', detail.nameInCheq ?? ''),
      ]),
  ];
}

/// قسم المبلغ بعد الجدول: المبلغ وعملته وتفقيطه في قسم واحد
/// The money section after the table: figure, currency, rate and words in one block.
FinanceDocSection financeVoucherAmountSection(
  VoucherDetail detail,
  FinanceDocumentTemplate template,
) {
  final summary = detail.summary;
  final entry = template == FinanceDocumentTemplate.entry;

  return FinanceDocSection('المبلغ والتفقيط', [
    FinanceDocField.amount(
      entry ? 'مبلغ السند' : 'المبلغ',
      financeNumber(summary.amount),
    ),
    if (!entry && summary.curName.isNotEmpty)
      FinanceDocField('العملة', summary.curName),
    if (!entry && detail.curPrice != 1)
      FinanceDocField('سعر الصرف', financeNumber(detail.curPrice)),
    if (entry) ...[
      FinanceDocField.amount(
        'إجمالي المدين',
        financeNumber(detail.totals.debit),
      ),
      FinanceDocField.amount(
        'إجمالي الدائن',
        financeNumber(detail.totals.credit),
      ),
    ],
    FinanceDocField.line('المبلغ كتابةً', detail.amountWords),
  ]);
}

/// نص شريط التعريف كما يُطبع في سطر واحد («التاريخ: …   |   الحالة: …»)
/// The identity strip as one printed line, right-to-left.
String financeIdentityText(List<(String, String)> identity) => identity
    .where((row) => row.$2.trim().isNotEmpty && row.$2.trim() != '—')
    .map((row) => '${row.$1}: ${row.$2}')
    .join('   |   ');
