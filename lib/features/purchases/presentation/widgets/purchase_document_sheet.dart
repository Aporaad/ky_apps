import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/widgets/report_letterhead_branding.dart';
import '../../../../core/widgets/report_signature_footer.dart';

/// ورقة مستند المشتريات على الشاشة — ترويسة وتذييل رسميان ونفس ترتيب المطبوع
/// The purchase document sheet on screen — official letterhead and footer, same order as print.
///
/// ── لماذا ورقة واحدة للفاتورة والمردود؟ لأن ما يراه المستخدم وما يُطبع يجب أن يكونا وجهين
///    لمستند واحد؛ اختلاف الترتيب بينهما يجعل الأرقام غير قابلة للمقابلة.
/// ── Why one sheet for invoice and return: what is viewed and what is printed must be two faces
///    of one document; a different order makes the figures impossible to reconcile.
class PurchaseDocumentSheet extends StatelessWidget {
  const PurchaseDocumentSheet({
    super.key,
    required this.letterhead,
    required this.title,
    required this.metaChips,
    required this.children,
    this.keeper = ReportSignatureFooter.storekeeper,
    this.compact = false,
  });

  final ReportLetterheadInfo letterhead;
  final String title;

  /// شارات تعريفية تحت العنوان (التاريخ/النوع/الفرع) — سطر واحد مضغوط
  /// Identity chips under the title (date/type/branch) — one compact line.
  final List<String> metaChips;

  final List<Widget> children;

  /// خانة الوسط في التذييل: أمين المخزن لمستندات المشتريات
  /// The middle signature slot: the storekeeper for purchase documents.
  final String keeper;

  /// وضع مضغوط لعرض الجوال — هوامش وخطوط أصغر بلا حذف أي حقل
  /// A compact mode for phones — smaller margins and type, no field dropped.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final padding = compact ? 10.0 : 16.0;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: EdgeInsets.all(padding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReportLetterheadBranding(info: letterhead, logoHeight: compact ? 44 : 56),
          const SizedBox(height: 6),
          const Divider(height: 1, thickness: 0.8, color: Color(0xFF9CA3AF)),
          const SizedBox(height: 6),
          Text(
            title,
            textAlign: TextAlign.center,
            softWrap: true,
            style: TextStyle(
              fontSize: compact ? 12.5 : 15,
              fontWeight: FontWeight.w900,
              color: Colors.black,
            ),
          ),
          if (metaChips.isNotEmpty) ...[
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 2,
              children: [
                for (final chip in metaChips)
                  Text(
                    chip,
                    style: TextStyle(
                      fontSize: compact ? 9 : 10,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          ...children,
          const SizedBox(height: 4),
          ReportSignatureFooter(keeper: keeper),
        ],
      ),
    );
  }
}

/// عنصر حقل واحد في شبكة المستند
/// One field item in the document grid.
class PurchaseInfoItem {
  const PurchaseInfoItem(
    this.label,
    this.value, {
    this.emphasize = false,
    this.span = false,
    this.section,
    this.startsRow = false,
    this.flex = 1,
  });

  final String label;
  final String value;
  final bool emphasize;

  /// يمتد على السطر كاملاً (البيان مثلاً)
  /// Spans the whole line (the note, for instance).
  final bool span;

  /// عنوان المجموعة التي يسبقها شريط عنوان ذهبي — نفس تقسيم مولّد PDF
  /// The group this field starts, printed under a gold caption band — the very grouping
  /// the PDF builder applies, so screen and sheet stay two faces of one document.
  final String? section;

  /// يبدأ سطراً جديداً — يعزل زوج «البيان / أدخلها» في آخر قسم التفاصيل.
  /// Starts a fresh row — isolates the «البيان / أدخلها» pair at the end of the
  /// details section.
  final bool startsRow;

  /// الوزن النسبي داخل السطر (البيان 3 وأدخلها 1).
  /// Relative width inside its row (the note 3, «أدخلها» 1).
  final int flex;
}

/// شبكة حقول المستند: ثلاثة حقول في السطر دائماً لتقليل الارتفاع
/// The document's field grid: always three per line to keep the sheet short.
///
/// ── لماذا ثلاثة ثابتة؟ لأن التبديل بين عمود وعمودين وثلاثة حسب العرض كان يضاعف ارتفاع
///    الورقة على الجوال، وهو أول ما شكا منه المستخدم.
/// ── Why fixed at three? Switching between one, two and three columns by width doubled the
///    sheet's height on phones — the very complaint this layout answers.
///
/// ── بلا مربعات فاصلة: لا إطار خارجي ولا خطوط بين الحقول. المجموعة تُعرَّف بشريط عنوان
///    ذهبي فقط، تماماً كما في مطبوعة PDF.
/// ── No separator boxes: no outer frame and no rules between fields. A group is defined only
///    by its gold caption band — exactly as the PDF sheet does it.
class PurchaseInfoGrid extends StatelessWidget {
  const PurchaseInfoGrid({super.key, required this.items, this.compact = false});

  final List<PurchaseInfoItem> items;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    var pending = <PurchaseInfoItem>[];
    String? lastSection;

    void flushRow() {
      if (pending.isEmpty) return;
      rows.add(_buildRow(pending));
      pending = <PurchaseInfoItem>[];
    }

    for (final item in items) {
      // بداية مجموعة جديدة: سطرها أولاً ثم شريط العنوان
      // A new group: close the running line, then paint its caption band.
      if (item.section != null && item.section != lastSection) {
        flushRow();
        lastSection = item.section;
        rows.add(_buildBand(item.section!, isFirst: rows.isEmpty));
      }

      if (item.span) {
        flushRow();
        rows.add(_buildSpan(item));
        continue;
      }

      // سطر جديد مفروض: يقفل السطر الجاري قبل إضافة الحقل
      // A forced new row: close the running row before adding the field.
      if (item.startsRow) flushRow();

      pending.add(item);

      if (pending.length == 3) flushRow();
    }

    flushRow();

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }

  /// بطاقة عنوان المجموعة — خلفية فاتحة (الثانوي الفاتح للتطبيق) خلف النص فقط، بمحاذاة البداية.
  /// The group's title chip — a LIGHT ground (the app's soft secondary tint) behind the text
  /// only (never the whole row), aligned to the leading (right under RTL) edge.
  Widget _buildBand(String title, {required bool isFirst}) {
    return Padding(
      padding: EdgeInsets.only(top: isFirst ? 0 : 5),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Container(
          color: AppColors.primary.withValues(alpha: 0.08),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.6),
          child: Text(
            title,
            style: TextStyle(
              fontSize: compact ? 8.5 : 9.5,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
              height: 1.2,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRow(List<PurchaseInfoItem> rowItems) {
    return Padding(
      // بلا حدود: التباعد الثابت الضيّق هو الفاصل الوحيد بين الحقول
      // No borders at all: tight fixed spacing is the only separator between fields.
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < rowItems.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(flex: rowItems[i].flex, child: _field(rowItems[i])),
          ],
          // الخانات الفارغة تحفظ محاذاة الأعمدة في السطر العادي فقط.
          // السطر المخصّص (البيان 3 + أدخلها 1) لا يُحشى بخانة فارغة تأكل من عرضه.
          // Empty slots keep a normal row's columns aligned; a custom-weight row (the note 3
          // + «أدخلها» 1) is never padded, so the pair owns the full width.
          if (!rowItems.any((item) => item.flex != 1))
            for (var i = rowItems.length; i < 3; i++) ...[
              const SizedBox(width: 8),
              const Expanded(child: SizedBox.shrink()),
            ],
        ],
      ),
    );
  }

  Widget _buildSpan(PurchaseInfoItem item) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2.5),
      child: _field(item),
    );
  }

  Widget _field(PurchaseInfoItem item) {
    final labelStyle = TextStyle(fontSize: 8.5, color: AppColors.textSecondary, height: 1.2);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(item.label, style: labelStyle, softWrap: true),
        const SizedBox(height: 1),
        Text(
          item.value.trim().isEmpty ? '—' : item.value,
          softWrap: true,
          style: TextStyle(
            fontSize: item.emphasize ? (compact ? 10.5 : 11.5) : (compact ? 9.5 : 10.5),
            fontWeight: item.emphasize ? FontWeight.w800 : FontWeight.w600,
            color: Colors.black,
            height: 1.3,
          ),
        ),
      ],
    );
  }
}

/// عمود في جدول المستند الثابت
/// One column in the document's fixed table.
class PurchaseSheetColumn {
  const PurchaseSheetColumn(
    this.label,
    this.flex, {
    this.numeric = false,
    this.wrap = false,
  });

  final String label;
  final int flex;
  final bool numeric;

  /// يلتف نص الخلية على سطرين بدل تصغيره — لعمود اسم الصنف العربي.
  /// Wraps the cell on two lines instead of shrinking it — for the Arabic item name.
  final bool wrap;
}

/// جدول سطور المستند: كل الأعمدة ظاهرة دائماً بلا تمرير جانبي
/// The document's line table: every column visible always, with no horizontal scrolling.
///
/// ── كيف تُعرض سبعة أعمدة على 360px؟ بالنِسَب لا بالتمرير: كل عمود يأخذ جزءاً من العرض
///    نفسه، والقيمة الرقمية تتقلّص بـ`FittedBox` بدل أن تُقصّ أو تُخفى. التمرير الجانبي كان
///    يخفي نصف الجدول عن المستخدم على الجوال، وهو ما طُلب إزالته.
/// ── How do seven columns fit 360 px? By ratios, not scrolling: each column takes a share of the
///    same width and a figure shrinks through FittedBox instead of being clipped or hidden.
///    Horizontal scrolling used to hide half the table on a phone — exactly what was removed.
class PurchaseFixedTable extends StatelessWidget {
  const PurchaseFixedTable({
    super.key,
    required this.columns,
    required this.rows,
    this.compact = false,
  });

  final List<PurchaseSheetColumn> columns;
  final List<List<String>> rows;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border, width: 0.8),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        children: [
          Container(
            // رأس الجدول بلون فاتح (ثانوي التطبيق الفاتح) بدل الذهبي — مطابق لعناوين الأقسام
            // Light table header (the app's soft secondary tint) instead of gold — matches the
            // section title chips and the sales items-table header.
            color: AppColors.primary.withValues(alpha: 0.08),
            padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 3),
            child: _row(
              [for (final column in columns) column.label],
              header: true,
            ),
          ),
          for (var i = 0; i < rows.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 3),
              // الخلفية والحد في decoration واحدة: تمرير color مع decoration
              // يُسقط الصفحة بخطأ Container (color == null || decoration == null).
              // Background and border share one decoration: passing color alongside
              // decoration asserts in Container and blanks the whole sheet.
              decoration: BoxDecoration(
                color: i.isOdd ? const Color(0xFFF9FAFB) : null,
                border: const Border(bottom: BorderSide(color: AppColors.divider)),
              ),
              child: _row(rows[i]),
            ),
        ],
      ),
    );
  }

  Widget _row(List<String> cells, {bool header = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        for (var i = 0; i < columns.length; i++)
          Expanded(
            flex: columns[i].flex,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1.5),
              child: header
                  // سطر واحد دائماً: التصغير يطال الخط لا توزيع الكلمات على أسطر.
                  // Always one line: shrinking affects the font, never wraps the header.
                  ? FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.center,
                      child: Text(
                        columns[i].label,
                        textAlign: TextAlign.center,
                        softWrap: false,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: compact ? 9.5 : 10,
                          fontWeight: FontWeight.w900,
                          color: Colors.black,
                          height: 1.2,
                        ),
                      ),
                    )
                  : columns[i].wrap
                      // عمود الاسم يلتف على سطرين بحجم مقروء بدل التصغير إلى نقطة.
                      // The name column wraps on two lines at a readable size instead of
                      // shrinking to a dot.
                      ? Text(
                          cells.length > i && cells[i].trim().isNotEmpty
                              ? cells[i]
                              : '—',
                          softWrap: true,
                          maxLines: 2,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: compact ? 9.5 : 10.5,
                            height: 1.4,
                            color: Colors.black,
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      : Align(
                          alignment: columns[i].numeric
                              ? Alignment.centerLeft
                              : Alignment.centerRight,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: columns[i].numeric
                                ? Alignment.centerLeft
                                : Alignment.centerRight,
                            child: Text(
                              cells.length > i && cells[i].trim().isNotEmpty
                                  ? cells[i]
                                  : '—',
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: compact ? 9.5 : 10.5,
                                height: 1.35,
                                color: Colors.black,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
            ),
          ),
      ],
    );
  }
}

/// شريط مجاميع المستند في صف واحد
/// The document's totals bar in a single row.
///
/// ── بلا مربعات: لا إطار حول الشريط ولا فواصل صندوقية بين الأرقام. يُفتح الشريط ويُغلق
///    بخط شعرّي فقط، والرقم المهم يتميّز بلونه وخط أساس تحته.
/// ── No boxes: neither a frame around the bar nor boxed separators between the figures. The
///    strip opens and closes with a hairline, and a key figure is marked by its colour and a
///    baseline rule — the same language the PDF totals strip uses.
class PurchaseTotalsBar extends StatelessWidget {
  const PurchaseTotalsBar({super.key, required this.items, this.compact = false});

  final List<(String, String, bool)> items;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 1, thickness: 0.6, color: AppColors.border),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: _cell(items[i])),
              ],
            ],
          ),
        ),
        const Divider(height: 1, thickness: 0.6, color: AppColors.border),
      ],
    );
  }

  Widget _cell((String, String, bool) entry) {
    final highlighted = entry.$3;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          entry.$1,
          textAlign: TextAlign.center,
          softWrap: true,
          style: TextStyle(
            fontSize: compact ? 8 : 9,
            color: highlighted ? AppColors.info : AppColors.textSecondary,
            fontWeight: highlighted ? FontWeight.w800 : FontWeight.w600,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            entry.$2,
            style: TextStyle(
              fontSize: highlighted ? (compact ? 11.5 : 13) : (compact ? 9.5 : 10.5),
              fontWeight: FontWeight.w900,
              color: highlighted ? AppColors.info : Colors.black,
            ),
          ),
        ),
        // خط الأساس يحلّ محلّ المربع القديم — يميز الرقم بلا إطار
        // The baseline rule replaces the old box — emphasis without a frame.
        if (highlighted)
          Container(
            width: 34,
            height: 1,
            margin: const EdgeInsets.only(top: 2),
            color: AppColors.info,
          ),
      ],
    );
  }
}
