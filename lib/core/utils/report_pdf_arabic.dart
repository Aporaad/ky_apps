import 'package:pdf/widgets.dart' as pw;
// nolint: implementation_imports — نستخدم مُشكِّل العربية الداخلي نفسه الذي
// يعتمد عليه مولّد PDF، لضمان تطابق التشكيل مع ما يرسمه المحرك فعلياً.
// We reuse the exact Arabic shaper the pdf engine itself relies on, so the shaping
// matches what the renderer draws. Single localized implementation import (pinned pdf).
import 'package:pdf/src/pdf/font/arabic.dart' as arabic_shaper; // ignore: implementation_imports

/// يُشكِّل النص العربي إلى أشكاله الاتصالّية (presentation forms) وبترتيب العرض
/// الصحيح (يميناً→يساراً) قبل تمريره إلى `pdf`.
///
/// السبب: حزمة `pdf` افتراضياً (`use_bidi=true, use_arabic=false`) تمرّر النص العربي
/// عبر `bidi.logicalToVisual` وهو يعيد ترتيب الكلمات دون وصل الحروف، فيظهر حرف
/// الياء/الألف المقصورة متضارباً في كلمات مثل «قطري»، «حجازي»، «الشميري».
///
/// دالة `arabic_shaper.convert` توصل الحروف داخل كل كلمة لكنها تُبقي ترتيب الكلمات
/// منطقياً (أول كلمة يساراً)، فينقلب الشكل عند العرض. لذلك نبني الترتيب المرئي بأنفسنا:
/// نقسم الكلمة إلى مقاطع، ثم نعكس ترتيب المقاطع ليصبح الناتج ترتيباً مرئياً صحيحاً،
/// ويُعرض باتجاه `ltr` حتى لا يعيد محرك `pdf` ترتيبه مرة أخرى (المسار rtl يطبّق Bidi
/// تلقائياً فيضاعف العكس). النصوص غير العربية (أرقام/إنجليزي/أكواد) تبقى كما هي.
///
/// ── قاعدة الأرقام (عطل «ظهر 58 على هيئة 85»): مقطع الأرقام/الأكواد وحدةٌ واحدة
///    تُقلَب مواضعها ولا تُقلَب محارفها. المقطع العربي يُعكس محرفاً محرفاً (تشكيل
///    بصري)، أما `58` و`40.57` و`CUT-01` فتبقى بترتيبها الأصلي. عكس محارفها مع
///    الكلمة كلها هو ما جعل اسم الصنف «الاتحاد ع58-1» يُطبع «الاتحاد ع85-1».
/// ── Number runs are atomic: their position flips with the RTL sequence, never their
///    internal order. An Arabic segment is mirrored character by character (visual
///    shaping), while `58`, `40.57` and `CUT-01` keep their own order. Mirroring them
///    along with the word is what printed «الاتحاد ع58-1» as «الاتحاد ع85-1».
///
/// Shapes Arabic into joined presentation forms AND builds visual order. `convert` joins
/// the letters within each word but keeps words in logical order (first word rendered
/// leftmost), which appears reversed. We therefore reverse the sequence of segments so the
/// string is in true visual order, then callers render it with `ltr` so the engine does not
/// run `logicalToVisual` again (double reversal). Non-Arabic strings are untouched.
String pdfArabic(String text) {
  if (text.isEmpty || !_hasArabic(text)) {
    return text;
  }

  // سطر بسطر: عكس الكلمات عبر الأسطر كان يقلب ترتيب السطور نفسها
  // Line by line: reversing words across lines used to flip the lines themselves.
  return text.split('\n').map(_visualLine).join('\n');
}

/// سطر واحد إلى ترتيبه المرئي: كلماته معكوسة الترتيب، كل كلمة بترتيبها المرئي.
/// One line to visual order: its words reversed, each word in its own visual order.
String _visualLine(String line) {
  if (line.isEmpty) {
    return line;
  }

  return <String>[
    for (final word in line.split(' ')) _visualWord(word),
  ].reversed.join(' ');
}

/// كلمة واحدة إلى ترتيبها المرئي (منطقي ← مرئي) بلا المساس بترتيب الأرقام داخلها.
/// One word to visual order (logical → visual) without disturbing its figures.
///
/// الكلمة تُقسم إلى ثلاثة أنواع مقاطع: مقطع عربي (يُشكَّل ثم يُعكس)، مقطع لاتيني/رقمي
/// (يبقى بترتيبه)، ومحرف محايد منفرد (يأخذ موضعه في العكس). ثم تُعكس المقاطع.
/// A word splits into three kinds of segment: an Arabic run (shaped, then reversed), a
/// Latin/numeric run (kept as is), and a single neutral character (reversed in place).
/// The segments themselves are then reversed.
String _visualWord(String word) {
  if (word.isEmpty || !_hasArabic(word)) {
    return word;
  }

  final runes = word.runes.toList(growable: false);
  final segments = <String>[];
  var index = 0;

  while (index < runes.length) {
    final rune = runes[index];

    if (_isArabicRune(rune)) {
      var end = index;
      while (end < runes.length && _isArabicRune(runes[end])) {
        end++;
      }
      // المقطع العربي يُشكَّل بترتيبه المنطقي: الوصل يحتاج الجار المنطقي لا المرئي
      // The Arabic run is shaped in logical order: joining needs the logical neighbour.
      segments.add(arabic_shaper.convert(String.fromCharCodes(runes, index, end)));
      index = end;
      continue;
    }

    if (_isLtrBlockRune(rune)) {
      var end = index + 1;
      while (end < runes.length) {
        if (_isLtrBlockRune(runes[end])) {
          end++;
          continue;
        }
        // الفاصل داخل الرقم لا يقسمه: 40.57 و1,234.50 و12:30 وحدات واحدة
        // A separator inside a figure never splits it: 40.57, 1,234.50, 12:30 stay whole.
        if (_isNumberSeparator(runes[end]) &&
            end + 1 < runes.length &&
            _isLtrBlockRune(runes[end + 1])) {
          end++;
          continue;
        }
        break;
      }
      segments.add(String.fromCharCodes(runes, index, end));
      index = end;
      continue;
    }

    // محرف محايد (شرطة، قوس، علامة ترقيم): يأخذ موضعه في العكس وحده، فلا يقسم رقماً
    // A neutral character (hyphen, bracket, punctuation) flips position alone.
    segments.add(String.fromCharCode(_mirroredRune(rune)));
    index++;
  }

  return segments.reversed.join();
}

/// الأقواس تُقلَب جهتها مع العربية كما يفعل محرك Bidi (خاصية Mirroring): القوس المفتوح
/// المنطقي يظهر مغلقاً في الترتيب المرئي، فنعكسه هنا وإلا طُبع «)استرشادي(».
/// Brackets flip orientation with Arabic the way a bidi engine mirrors them: the logical
/// opening bracket is the visual closing one. Without this a title prints «)استرشادي(».
int _mirroredRune(int rune) => _mirrored[rune] ?? rune;

/// أزواج الأقواس المتناظرة في الترتيب المرئي / Bracket pairs that mirror in visual order.
const Map<int, int> _mirrored = <int, int>{
  0x28: 0x29, // ( )
  0x29: 0x28, // ) (
  0x5B: 0x5D, // [ ]
  0x5D: 0x5B, // ] [
  0x7B: 0x7D, // { }
  0x7D: 0x7B, // } {
  0x3C: 0x3E, // < >
  0x3E: 0x3C, // > <
  0xAB: 0xBB, // « »
  0xBB: 0xAB, // » «
};

/// هل المحرف من حروف الكتابة العربية التي تُشكَّل وتُعكس محارفها؟
/// Whether the rune belongs to the Arabic script and is shaped/mirrored.
///
/// ── الأرقام العربية-الهندية (٠..٩ و۰..۹) مستثناة: هي أرقام لا حروف، فترتيبها يبقى.
/// ── Arabic-Indic digits (٠..٩, ۰..۹) are excluded: they are figures, not letters.
bool _isArabicRune(int rune) {
  if ((rune >= 0x0660 && rune <= 0x0669) || (rune >= 0x06F0 && rune <= 0x06F9)) {
    return false;
  }

  return (rune >= 0x0600 && rune <= 0x06FF) ||
      (rune >= 0x0750 && rune <= 0x077F) ||
      (rune >= 0x08A0 && rune <= 0x08FF) ||
      (rune >= 0xFB50 && rune <= 0xFDFF) ||
      (rune >= 0xFE70 && rune <= 0xFEFF);
}

/// هل المحرف من مقطع يُقرأ من اليسار إلى اليمين (لاتيني/أرقام) فيبقى بترتيبه؟
/// Whether the rune belongs to a left-to-right block (Latin/digits) that keeps its order.
bool _isLtrBlockRune(int rune) {
  return (rune >= 0x30 && rune <= 0x39) || // 0..9
      (rune >= 0x41 && rune <= 0x5A) || // A..Z
      (rune >= 0x61 && rune <= 0x7A) || // a..z
      (rune >= 0x0660 && rune <= 0x0669) || // ٠..٩
      (rune >= 0x06F0 && rune <= 0x06F9); // ۰..۹
}

/// الفواصل التي تبقى داخل الرقم: الفاصلة العشرية والآلاف والنقطتان والشرطة المائلة.
/// Separators that stay inside a figure: decimal, thousands, colon and slash.
bool _isNumberSeparator(int rune) =>
    rune == 0x2E || rune == 0x2C || rune == 0x3A || rune == 0x2F;

/// هل يحتوي النص على محرف عربي واحد على الأقل (U+0600..U+06FF)؟
/// Whether the string contains at least one Arabic character (Arabic block).
bool _hasArabic(String text) {
  for (final rune in text.runes) {
    if (rune >= 0x0600 && rune <= 0x06FF) {
      return true;
    }
  }
  return false;
}

/// اتجاه عرض موحّد لكل نصوص PDF المشكَّلة: ltr حتى لا يعيد المحرك ترتيب النص المُشكَّل
/// مسبقاً. المُحاذاة تُضبط عبر `textAlign` فقط.
/// Unified render direction for pre-shaped PDF text: ltr so the engine never re-orders an
/// already-shaped string. Positioning is controlled solely through `textAlign`.
const pw.TextDirection kPdfShapedTextDirection = pw.TextDirection.ltr;
