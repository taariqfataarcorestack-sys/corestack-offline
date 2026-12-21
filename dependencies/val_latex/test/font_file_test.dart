@TestOn('vm')
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:val_latex/advanced.dart';

void main() {
  test('TrueType (glyf) outlines: Noto Sans', () {
    final font = OpenTypeFont.parse(
      File('test/fonts/NotoSans-Regular.ttf').readAsBytesSync(),
    );
    expect(font.tableTags, contains('glyf'));
    expect(font.math, isNull);
    for (var g = 0; g < font.glyphCount; g++) {
      font.outline(g);
    }
    final o = font.outline(font.glyphForCodePoint('o'.codeUnitAt(0)));
    expect(o.commands.whereType<QuadTo>(), isNotEmpty);
    expect(o.bounds.yMax / font.unitsPerEm, closeTo(0.546, 0.002));
    expect(() => MathFont(font), throwsA(isA<FontFormatException>()));
  });

  const stix = '/System/Library/Fonts/Supplemental/STIXTwoMath.otf';
  test('STIX Two Math: math kerning and a second MATH font', () {
    final font = MathFont.fromBytes(File(stix).readAsBytesSync());
    expect(font.constant('axisHeight'), greaterThan(0.2));
    final withKern = [
      for (var c = 0x1D434; c < 0x1D468; c++)
        if (font.kern(font.glyph(c)) != null) c,
    ];
    expect(withKern, isNotEmpty);
    final k = font.kern(font.glyph(withKern.first))!;
    final corner = k.topRight ?? k.bottomRight ?? k.topLeft ?? k.bottomLeft;
    expect(corner!.kerns.length, corner.heights.length + 1);
  }, skip: File(stix).existsSync() ? false : 'STIX Two Math not installed');

  group('a corrupt cmap cannot hang the font', () {
    // Byte offset of the cmap subtable for (platform, encoding), or null.
    int? subtable(ByteData d, int platform, int encoding) {
      final tables = d.getUint16(4);
      for (var i = 0; i < tables; i++) {
        final r = 12 + i * 16;
        if (d.getUint32(r) != 0x636D6170) continue; // 'cmap'
        final cmap = d.getUint32(r + 8);
        for (var j = 0; j < d.getUint16(cmap + 2); j++) {
          final e = cmap + 4 + j * 8;
          if (d.getUint16(e) == platform && d.getUint16(e + 2) == encoding) {
            return cmap + d.getUint32(e + 4);
          }
        }
      }
      return null;
    }

    test('format 12 with a huge group count and range', () {
      final bytes = File(
        'test/fonts/math/LibertinusMath.otf',
      ).readAsBytesSync();
      final d = ByteData.sublistView(bytes);
      final o = subtable(d, 3, 10)!;
      expect(d.getUint16(o), 12);
      d.setUint32(o + 12, 0x7FFFFFFF); // numGroups
      d.setUint32(o + 16 + 4, 0xFFFFFFFF); // first group's end
      final font = OpenTypeFont.parse(bytes);
      expect(font.codePoints.length, lessThanOrEqualTo(0x110000));
    }, timeout: const Timeout(Duration(seconds: 30)));
  });
}
