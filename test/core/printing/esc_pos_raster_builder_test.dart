import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/printing/services/esc_pos_raster_builder.dart';

/// اختبارات بناء أوامر ESC/POS النقطية — دوال خالصة بلا أجهزة
/// Tests for the pure ESC/POS raster command builders.
void main() {
  group('bitmapFromPixels', () {
    test('converts a 2x2 RGBA image into packed rows (MSB first, black=1)', () {
      // بكسلان: أسود ثم أبيض في الصف الأول، أبيض ثم أسود في الصف الثاني
      // Row 1: black then white; row 2: white then black.
      final pixels = Uint8List.fromList([
        0, 0, 0, 255, // black
        255, 255, 255, 255, // white
        255, 255, 255, 255, // white
        0, 0, 0, 255, // black
      ]);

      final bitmap = bitmapFromPixels(width: 2, height: 2, pixels: pixels);

      expect(bitmap.length, 2);
      expect(bitmap[0], 0x80); // leftmost dot black
      expect(bitmap[1], 0x40); // second dot black
    });

    test('transparent pixels count as white and grayscale works', () {
      final rgba = Uint8List.fromList([
        0, 0, 0, 0, // transparent black -> white
        0, 0, 0, 255, // opaque black
      ]);
      expect(bitmapFromPixels(width: 2, height: 1, pixels: rgba)[0], 0x40);

      final gray = Uint8List.fromList([0, 255]);
      expect(bitmapFromPixels(width: 2, height: 1, pixels: gray)[0], 0x80);
    });
  });

  group('buildRasterCommand', () {
    test('resets alignment and left margin, then carries the GS v 0 header', () {
      final bitmap = Uint8List.fromList([0x80, 0x40]);
      final command = buildRasterCommand(
        bitmap: bitmap,
        widthBytes: 2,
        height: 1,
      );

      expect(command[0], 0x1B);
      expect(command[1], 0x40);
      // ESC a 0 — محاذاة لليسار / align left
      expect(command.sublist(2, 5), [0x1B, 0x61, 0x00]);
      // GS L 0 0 — إلغاء الهامش الأيسر / clear the left margin
      expect(command.sublist(5, 9), [0x1D, 0x4C, 0x00, 0x00]);
      expect(command[9], 0x1D);
      expect(command[10], 0x76);
      expect(command[11], 0x30);
      expect(command[12], 0x00);
      expect(command[13], 2); // xL
      expect(command[14], 0); // xH
      expect(command[15], 1); // yL
      expect(command[16], 0); // yH
      expect(command[17], 0x80);
      expect(command[18], 0x40);
      // feed + cut at the end
      expect(command.sublist(command.length - 4), [0x1D, 0x56, 0x42, 0x00]);
    });

    test('returns empty bytes on invalid input', () {
      expect(
        buildRasterCommand(bitmap: Uint8List(0), widthBytes: 0, height: 0),
        isEmpty,
      );
    });
  });

  group('scalePixelsWidth', () {
    test('shrinks the row width and keeps the leftmost pixels', () {
      final pixels = Uint8List.fromList([
        10, 20, 30, 255, 40, 50, 60, 255, // row 1
        70, 80, 90, 255, 100, 110, 120, 255, // row 2
      ]);
      final scaled = scalePixelsWidth(
        width: 2,
        height: 2,
        pixels: pixels,
        targetWidth: 1,
      );
      expect(scaled.length, 1 * 2 * 4);
      expect(scaled.sublist(0, 4), [10, 20, 30, 255]);
      expect(scaled.sublist(4, 8), [70, 80, 90, 255]);
    });

    test('returns the pixels unchanged when no shrink is needed', () {
      final pixels = Uint8List.fromList([1, 2, 3, 255]);
      expect(
        scalePixelsWidth(width: 1, height: 1, pixels: pixels, targetWidth: 1),
        pixels,
      );
    });
  });

  test('chunkBytes splits without losing data', () {
    final data = Uint8List.fromList(List.generate(5000, (i) => i % 256));
    final chunks = chunkBytes(data, chunkSize: 2048);

    expect(chunks.length, 3);
    expect(chunks[0].length, 2048);
    expect(chunks[2].length, 5000 - 4096);
    final merged = <int>[for (final chunk in chunks) ...chunk];
    expect(merged, data);
  });
}
