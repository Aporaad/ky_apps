import 'dart:io' show ZLibCodec;

/// قارئ bytes لملف PDF من إنتاج التطبيق: صفحاته وما كُتب فيها حرفياً.
/// A byte-level reader for the app's own PDFs: its pages and what they really wrote.
///
/// ── لماذا على الملف لا على الشاشة؟ لأن `dart:pdf` لا يُرسم بل يُكتب: الأدلة يجب أن تُقرأ
///    من التدفق نفسه — من `MediaBox` للصفحة، ومن `q … cm … Q` مع `Tf` لموضع النص وحجمه.
///    أي اختبار «شكلها تمام» بلا قراءة هو ما أبقى أعطال الطباعة حيّة سابقاً.
/// ── Why the file and not the widget tree: `dart:pdf` paints nothing, it writes. Evidence has
///    to come from the stream itself — `MediaBox` for the page, and the live `q … cm … Q`
///    translations paired with each `Tf` for a run's left edge and font size. An untested PDF
///    builder is exactly what kept print defects alive before.

/// يفكّ ضغط تدفقات المستند: ما لم يُفكّ يُتخطّى (ملفات خط ثنائية أو غير مضغوطة)
/// Inflates the document's streams; anything that will not inflate is skipped.
List<String> pdfInflatedStreams(List<int> bytes) {
  final text = String.fromCharCodes(bytes);
  final blocks = RegExp(r'stream\r?\n(.*?)endstream', dotAll: true);
  final codec = ZLibCodec();
  final out = <String>[];

  for (final block in blocks.allMatches(text)) {
    // نهاية التدفق تسبق `endstream` بمسافة سطرية: تُزال قبل فكّ الضغط
    // A stream ends with a line break before `endstream`; drop it or inflate complains.
    final units = block.group(1)!.codeUnits;
    var stop = units.length;
    while (stop > 0 && (units[stop - 1] == 0x0a || units[stop - 1] == 0x0d)) {
      stop--;
    }

    try {
      final decoded = String.fromCharCodes(codec.decode(units.sublist(0, stop)));
      if (decoded.contains('Tf') || decoded.contains('re')) out.add(decoded);
    } catch (_) {
      // ليس تدفق محتوى مضغوطاً
      // Not a compressed content stream.
    }
  }

  return out;
}

/// [عرض، ارتفاع] كل صفحة كما يقرؤها القارئ من MediaBox لا بعدّ نصّ
/// The [width, height] of every page, read from its own MediaBox entry.
List<List<double>> pdfMediaBoxes(List<int> bytes) => RegExp(
      r'/MediaBox\s*\[\s*0\s+0\s+([\d.]+)\s+([\d.]+)',
    ).allMatches(String.fromCharCodes(bytes)).map((m) => [
      double.parse(m.group(1)!),
      double.parse(m.group(2)!),
    ]).toList();

/// كل مطارة نص: [يسار صندوق النص المطلق، حجم الخط]. يسار النص مجموع التراجم الحيّة
/// لا آخرها، لأن `dart:pdf` يترجم كل طبقة بـ`q … cm … Q` مستقلة.
/// Every text run: [absolute box left, font size]. The absolute left is the SUM of the live
/// translations, not the last one, because `dart:pdf` translates each layer on its own.
List<List<double>> pdfTextRuns(List<int> bytes) {
  final ops = RegExp(
    r'\bq\b|\bQ\b|1 0 0 1 (-?[\d.]+) -?[\d.]+ cm|/F\d+ (-?[\d.]+) Tf',
  );
  final out = <List<double>>[];

  for (final stream in pdfInflatedStreams(bytes)) {
    final stack = <double>[0];
    var left = 0.0;
    for (final op in ops.allMatches(stream)) {
      final token = op.group(0)!.trim();
      if (token == 'q') {
        stack.add(left);
      } else if (token == 'Q') {
        if (stack.length > 1) left = stack.removeLast();
      } else if (op.group(1) != null) {
        left += double.parse(op.group(1)!);
      } else {
        out.add([left, double.parse(op.group(2)!)]);
      }
    }
  }

  return out;
}

/// أحجام الخطوط عند يسار معيّن — للتفريق بين خانة وأخرى عند نفس العرض
/// The font sizes drawn at a given left edge, telling two cells of the same width apart.
List<double> pdfSizesAt(List<List<double>> runs, double left, {double tolerance = 0.6}) =>
    runs
        .where((r) => (r[0] - left).abs() < tolerance)
        .map((r) => r[1])
        .toList();

/// كل أحجام الخط التي كُتبت في المستند — بصمة التصميم: حجم فريد يظهر أو يختفي بدلالة شرط
/// Every font size written in the document — the layout's fingerprint: a unique size appearing
/// or disappearing is what proves a conditional element really switched.
List<double> pdfAllSizes(List<int> bytes) =>
    pdfTextRuns(bytes).map((r) => r[1]).toList();

/// نصّ التدفقات مفكوكاً: البحث فيه عن عامل لون `r g b rg` يثبت أن اللون طُبِع أو لم يُطبَع،
/// وهو الدليل الوحيد على شرط لوني مثل «الأحمر للمستعجل فقط». لا بعدّ نص ولا تقدير شكل.
/// The inflated streams as text: searching them for an `r g b rg` operator proves a colour was
/// or was not painted — the only honest evidence for a colour rule like "red is for rush bills".
String pdfInflatedText(List<int> bytes) => pdfInflatedStreams(bytes).join('\n');

/// عامل لون تعبئة بنقاط RGB كما يكتبها `dart:pdf` حرفياً: خمس خانات ثم تُحذف الأصفار
/// اللاحقة والنقطة trailing — فـ 1 تُكتب "1" لا "1.00000" (`PdfNum.output`).
/// The fill-colour operator exactly as `dart:pdf` writes it: five decimals, then trailing
/// zeroes and the dangling point are stripped, so 1 becomes "1", never "1.00000".
String pdfFillOperator(int rgb) {
  String channel(int value) {
    var text = (value / 255).toStringAsFixed(5);
    if (text.contains('.')) {
      var end = text.length - 1;
      while (text[end] == '0') {
        end--;
      }
      if (text[end] == '.') end--;
      text = text.substring(0, end + 1);
    }
    return text;
  }

  return '${channel((rgb >> 16) & 0xFF)} '
      '${channel((rgb >> 8) & 0xFF)} '
      '${channel(rgb & 0xFF)} rg';
}
