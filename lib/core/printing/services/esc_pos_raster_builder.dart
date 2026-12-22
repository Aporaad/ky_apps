import 'dart:typed_data';

/// أدوات بناء أوامر ESC/POS النقطية — دوال خالصة قابلة للاختبار الوحدوي
/// Pure ESC/POS raster command builders — unit-testable helpers.
///
/// الطابعات الحرارية الشائعة لا تدعم العربية نصياً، لذا يُحوَّل سند الكاشير PDF
/// إلى صورة نقطية ثم تُرسل بأمر `GS v 0`.
/// Common thermal printers do not print Arabic as text, so the cashier PDF is
/// rasterised and sent as a `GS v 0` bitmap.

/// تحويل بكسل RGBA (أو رمادي 1 بايت/بكسل) إلى صفوف نقطية أحادية بت
/// Convert RGBA (or 1-byte grayscale) pixels into packed 1-bit bitmap rows.
///
/// 1 = نقطة سوداء (حبر)، 0 = أبيض. البت الأعلى هو أيسر نقطة في البايت.
/// 1 = black dot, 0 = white. The MSB is the leftmost dot in the byte.
Uint8List bitmapFromPixels({
  required int width,
  required int height,
  required Uint8List pixels,
}) {
  if (width <= 0 || height <= 0) return Uint8List(0);

  final bytesPerRow = (width + 7) ~/ 8;
  final out = Uint8List(bytesPerRow * height);

  // اكتشاف عدد القنوات من طول المصفوفة (4 RGBA أو 3 RGB أو 1 رمادي)
  // Detect channel count from the buffer length (4 RGBA, 3 RGB or 1 grayscale).
  final pixelCount = width * height;
  int channels;
  if (pixels.length >= pixelCount * 4) {
    channels = 4;
  } else if (pixels.length >= pixelCount * 3) {
    channels = 3;
  } else {
    channels = 1;
  }

  for (var y = 0; y < height; y++) {
    final rowOffset = y * bytesPerRow;
    for (var x = 0; x < width; x++) {
      final index = (y * width + x) * channels;
      if (index >= pixels.length) continue;

      int luminance;
      if (channels == 1) {
        luminance = pixels[index];
      } else {
        final r = pixels[index];
        final g = pixels[index + 1];
        final b = pixels[index + 2];
        final a = channels == 4 ? pixels[index + 3] : 255;
        // خلفية شفافة تُعامل كأبيض / transparent background counts as white.
        if (a < 16) {
          luminance = 255;
        } else {
          luminance = ((r * 299 + g * 587 + b * 114) ~/ 1000);
        }
      }

      // حدّ أسود: أقل من 128 = حبر
      // Black threshold: below 128 becomes ink.
      if (luminance < 128) {
        final byteIndex = rowOffset + (x >> 3);
        out[byteIndex] |= 0x80 >> (x & 7);
      }
    }
  }

  return out;
}

/// تصغير عرض الصورة النقطية إلى [targetWidth] نقطة بأخذ أقرب بكسل.
/// Shrink the bitmap width to [targetWidth] dots by nearest-neighbour sampling.
///
/// يُستخدم لملاءمة عرض الصفحة لعرض رأس الطباعة، إذ تتجاهل الطابعة ما يتجاوز
/// عرض الرأس فيظهر السند مقصوصاً أو مشوّهاً.
/// Used to fit the page width to the print head: a wider image is clipped by the
/// printer and the receipt comes out cut or distorted.
Uint8List scalePixelsWidth({
  required int width,
  required int height,
  required Uint8List pixels,
  required int targetWidth,
}) {
  if (width <= 0 || height <= 0 || targetWidth <= 0 || targetWidth >= width) {
    return pixels;
  }
  final pixelCount = width * height;
  final int channels;
  if (pixels.length >= pixelCount * 4) {
    channels = 4;
  } else if (pixels.length >= pixelCount * 3) {
    channels = 3;
  } else {
    channels = 1;
  }
  final out = Uint8List(targetWidth * height * channels);
  for (var y = 0; y < height; y++) {
    final srcRow = y * width * channels;
    final dstRow = y * targetWidth * channels;
    for (var x = 0; x < targetWidth; x++) {
      final srcIndex = srcRow + ((x * width) ~/ targetWidth) * channels;
      final dstIndex = dstRow + x * channels;
      for (var c = 0; c < channels; c++) {
        out[dstIndex + c] = pixels[srcIndex + c];
      }
    }
  }
  return out;
}

/// بناء أمر طباعة الصورة النقطية الكامل لـ ESC/POS
/// Build the full ESC/POS raster-print command.
///
/// [bitmap] يجب أن تكون صفوفاً بعرض [widthBytes] لكل صف (كما تُخرجها `bitmapFromPixels`).
/// [bitmap] must be rows of [widthBytes] each (as produced by `bitmapFromPixels`).
Uint8List buildRasterCommand({
  required Uint8List bitmap,
  required int widthBytes,
  required int height,
  bool cutPaper = true,
  int feedLines = 4,
}) {
  if (widthBytes <= 0 || height <= 0 || bitmap.isEmpty) {
    return Uint8List(0);
  }

  // ESC @ (2) + ESC a 0 (3) + GS L 0 0 (4) + GS v 0 header (8)
  final headerLength = 2 + 3 + 4 + 8;
  final feedLength = 3; // ESC d n
  final cutLength = cutPaper ? 4 : 0;
  final total = headerLength + bitmap.length + feedLength + cutLength;
  final out = BytesBuilder(copy: false);

  // ESC @ — تهيئة الطابعة
  // ESC @ — initialise the printer.
  out.add(const [0x1B, 0x40]);

  // ESC a 0 — محاذاة لليسار، و GS L 0 0 — إلغاء الهامش الأيسر. بعض الطابعات
  // تحتفظ بمحاذاة أو هامش من مهمة سابقة فينزاح السند يميناً ويُقصّ أوله.
  // ESC a 0 — align left, and GS L 0 0 — clear the left margin. Some printers keep
  // an alignment or margin from an earlier job, shifting the receipt to the right.
  out.add(const [0x1B, 0x61, 0x00]);
  out.add(const [0x1D, 0x4C, 0x00, 0x00]);

  // GS v 0 m xL xH yL yH  (m = 0 عادي)
  // GS v 0 m xL xH yL yH  (m = 0 normal).
  out.add([
    0x1D,
    0x76,
    0x30,
    0x00,
    widthBytes & 0xFF,
    (widthBytes >> 8) & 0xFF,
    height & 0xFF,
    (height >> 8) & 0xFF,
  ]);

  out.add(bitmap);

  // ESC d n — تغذية الورق
  // ESC d n — feed lines.
  out.add([0x1B, 0x64, feedLines.clamp(0, 255)]);

  // GS V 66 0 — قطع الورق
  // GS V 66 0 — partial cut.
  if (cutPaper) {
    out.add(const [0x1D, 0x56, 0x42, 0x00]);
  }

  final bytes = out.toBytes();
  assert(bytes.length == total, 'ESC/POS command size mismatch');
  return bytes;
}

/// تقسيم بايتات الأمر إلى شرائح صغيرة لتناسب حزم البلوتوث
/// Split the command bytes into small chunks that fit Bluetooth packets.
List<Uint8List> chunkBytes(Uint8List data, {int chunkSize = 2048}) {
  if (data.isEmpty) return const [];
  final size = chunkSize <= 0 ? 2048 : chunkSize;
  final chunks = <Uint8List>[];
  for (var offset = 0; offset < data.length; offset += size) {
    final end = (offset + size < data.length) ? offset + size : data.length;
    chunks.add(Uint8List.sublistView(data, offset, end));
  }
  return chunks;
}
