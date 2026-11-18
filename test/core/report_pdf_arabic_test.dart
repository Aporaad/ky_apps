import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/utils/report_pdf_arabic.dart';

/// ترتيب محارف النص كما يرسمها محرك النص فعلياً، من اليسار إلى اليمين — أي ما تراه
/// العين على الشاشة، وهي المرجعية التي يجب أن يطابقها المطبوع.
/// The order the text engine actually paints the characters in, left to right — what the eye
/// sees on screen, the reference the printout has to match.
String paintedOrder(String text) {
  final builder = ui.ParagraphBuilder(
    ui.ParagraphStyle(textDirection: ui.TextDirection.rtl, fontSize: 20),
  )
    ..pushStyle(ui.TextStyle(fontSize: 20))
    ..addText(text);
  final paragraph = builder.build()
    ..layout(const ui.ParagraphConstraints(width: 1000));

  final runes = text.runes.toList(growable: false);
  final placed = <(double, String)>[];

  for (var i = 0; i < runes.length; i++) {
    final boxes = paragraph.getBoxesForRange(i, i + 1);
    if (boxes.isEmpty) continue;
    placed.add((boxes.first.left, String.fromCharCode(runes[i])));
  }

  placed.sort((a, b) => a.$1.compareTo(b.$1));

  return placed.map((entry) => entry.$2).join();
}

/// الأرقام والعلامات وحدها بترتيبها المرئي — الجزء المشترك بين نص الشاشة (حروف أساسية)
/// ونص المطبوع (حروف اتصالّية)، فبه وحده تُقارن المرجعيتان.
/// Figures and marks alone in visual order — the only part comparable between the screen's
/// basic letters and the printout's presentation forms.
String figuresOnly(String text) => text.runes
    .where((rune) => rune < 0x0600)
    .map(String.fromCharCode)
    .join();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('pdfArabic — Arabic shaping for PDF (fix "ي" collision)', () {
    test('shapes pure-Arabic complaint words into presentation forms', () {
      // كل كلمة عربية يجب أن تتحول إلى أشكال اتصالّية (U+FED0..FEFF / FE70..FEAF)
      for (final word in ['قطري', 'حجازي', 'الشميري', 'الكبودي للخياطة الرجالية']) {
        final shaped = pdfArabic(word);
        expect(shaped, isNotEmpty);
        // وجود محرف في نطاق Arabic Presentation Forms يدل على نجاح التشكيل
        final hasPresentationForm =
            shaped.runes.any((r) => r >= 0xFE70 && r <= 0xFEFF);
        expect(hasPresentationForm, isTrue,
            reason: '«$word» لم يُشكَّل إلى صور اتصالّية: $shaped');
      }
    });

    test('leaves non-Arabic strings untouched (numbers, English, codes)', () {
      for (final s in ['', '123', '1,234.50', 'ABC', 'CUT-01', '780154000']) {
        expect(pdfArabic(s), s, reason: 'يجب ألّا يتغيّر النص غير العربي: $s');
      }
    });

    test('reverses word order so RTL prints right-first (fixes reversal bug)',
        () {
      // «كشف مجموعة عمل القصاصين» — convert يوصل الحروف لكنه يُبقي ترتيب الكلمات
      // منطقياً، لذا نعكس ترتيب الكلمات ليصبح أول كلمات الناتج هو آخر كلمات المدخل.
      // convert joins letters but keeps logical word order; pdfArabic reverses the
      // words so the LAST logical word becomes the FIRST output word (visual RTL).
      const phrase = 'كشف مجموعة عمل القصاصين';
      final output = pdfArabic(phrase).split(' ');
      // عدد الكلمات محفوظ (لا دمج ولا فقدان)
      // Word count is preserved (no merging or loss).
      expect(output.length, phrase.split(' ').length);
      // أول كلمة في الناتج = تشكيل آخر كلمة منطقية (القصاصين)، وآخرها = كشف
      // First output word = shaping of the last logical word; last = first word.
      expect(output.first, pdfArabic('القصاصين'));
      expect(output.last, pdfArabic('كشف'));
    });
  });

  group('pdfArabic — figures glued to Arabic words (58 must not print as 85)', () {
    // ── العطل كما رفعه المستخدم: اسم الصنف «الاتحاد ع58-1» يُطبع في قوالب المخازن
    //    «الاتحاد ع85-1»، بينما الشاشة تعرضه صحيحاً. السبب أن تشكيل العربية كان يعكس
    //    محارف الكلمة كلها — بما فيها الأرقام — فصار 58 هو 85. الأرقام مقطع يُقلَب
    //    موضعه في السطر ولا تُقلَب محارفه.
    // ── The reported defect: the item name «الاتحاد ع58-1» prints as «الاتحاد ع85-1» in
    //    the stores templates while the screen shows it correctly. Arabic shaping mirrored
    //    every character of the word — digits included — so 58 became 85. A figure run flips
    //    its position in the line, never its own characters.
    test('a digit run glued to a word keeps its own order', () {
      expect(pdfArabic('ع58-1'), '1-58${pdfArabic('ع')}');
      expect(
        pdfArabic('الاتحاد ع58-1'),
        '1-58${pdfArabic('ع')} ${pdfArabic('الاتحاد')}',
        reason: 'اسم الصنف المبلَّغ عنه يجب أن يطبع أرقامه بترتيبها',
      );
      expect(
        pdfArabic('ايبها ملون ع58'),
        '58${pdfArabic('ع')} ${pdfArabic('ملون')} ${pdfArabic('ايبها')}',
      );
    });

    test('a figure with separators is never split', () {
      expect(pdfArabic('ع40.57'), '40.57${pdfArabic('ع')}');
      expect(pdfArabic('قطعة 1,234.50'), '1,234.50 ${pdfArabic('قطعة')}');
      expect(pdfArabic('ع1,234.50'), '1,234.50${pdfArabic('ع')}');
      // الرقم وحده بلا عربية لا يُمَس أصلاً
      // A figure on its own, with no Arabic, is not touched at all.
      expect(pdfArabic('40.57'), '40.57');
    });

    test('the printout places every figure where the screen paints it', () {
      // المطبوع والشاشة وجهان لمستند واحد: نفس موضع كل رقم ونقطة وشرطة
      // Printout and screen are two faces of one document: the same spot for every digit,
      // dot and hyphen.
      for (final name in <String>[
        'الاتحاد ع58-1',
        'ايبها ملون ع58',
        'قطعة 40.57',
        'ع1,234.50',
        'خالد 58',
      ]) {
        expect(
          figuresOnly(pdfArabic(name)),
          figuresOnly(paintedOrder(name)),
          reason: 'ترتيب الأرقام في المطبوع يخالف الشاشة في «$name»',
        );
      }
    });

    test('brackets flip with the text, the way bidi mirrors them', () {
      // «كشف جرد مخزني (استرشادي)» — القوس المنطقي المفتوح يصبح مرئياً مغلقاً، وإلا
      // طُبع العنوان «)استرشادي(» في كل تقرير يحمل قوسين.
      // The logical opening bracket is the visual closing one; without mirroring every
      // title with brackets printed «)استرشادي(».
      final shaped = pdfArabic('استرشادي');
      expect(
        pdfArabic('كشف جرد مخزني (استرشادي)'),
        contains('($shaped)'),
        reason: 'الأقواس لم تُعكس جهتها مع العربية',
      );
    });

    test('lines stay in order — only words inside a line are reversed', () {
      expect(
        pdfArabic('السطر الأول 58\nالسطر الثاني 85'),
        '${pdfArabic('السطر الأول 58')}\n${pdfArabic('السطر الثاني 85')}',
        reason: 'عكس الكلمات عبر الأسطر كان يقلب ترتيب السطور نفسها',
      );
    });
  });
}
