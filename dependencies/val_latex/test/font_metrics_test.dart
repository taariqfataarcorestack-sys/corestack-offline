import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:val_latex/advanced.dart';

// The OS/2, hhea, post, head and kern metric getters of OpenTypeFont,
// against the values fontTools reads from the bundled fonts, and their
// nulls for fonts without those tables.
void main() {
  group('Latin Modern Math', () {
    final font = MathFont.latinModern.font;
    test('OS/2', () {
      expect(font.typoAscender, 806);
      expect(font.typoDescender, -194);
      expect(font.typoLineGap, 200);
      expect(font.winAscent, 3560);
      expect(font.winDescent, 3060);
      expect(font.fsSelection, 192);
      expect(font.useTypoMetrics, isTrue);
      expect(font.fsType, 12);
      expect(font.weightClass, 400);
    });
    test('hhea, post and head', () {
      expect(font.lineGap, 200);
      expect(font.underlinePosition, -220);
      expect(font.underlineThickness, 40);
      expect(font.italicAngle, 0);
      expect(font.isFixedPitch, isFalse);
      expect(font.macStyle, 0);
      expect(font.bbox, (xMin: -1042, yMin: -3060, xMax: 4082, yMax: 3560));
    });
    test('raw tables', () {
      final os2 = font.tableBytes('OS/2')!;
      expect(os2.length, font.tableLength('OS/2'));
      expect(ByteData.sublistView(os2).getInt16(68), font.typoAscender);
      expect(font.bytes[font.tableOffset('OS/2')!], os2[0]);
      expect(font.tableBytes('XXXX'), isNull);
      expect(font.kernPair(1, 2), 0);
    });
  });

  test('STIX Two Math', () {
    final font = MathFont.stixTwo.font;
    expect(font.typoAscender, 762);
    expect(font.typoDescender, -238);
    expect(font.typoLineGap, 250);
    expect(font.winAscent, 2627);
    expect(font.winDescent, 1641);
    expect(font.fsSelection, 64);
    expect(font.useTypoMetrics, isFalse);
    expect(font.fsType, 0);
    expect(font.lineGap, 250);
    expect(font.underlinePosition, -78);
    expect(font.underlineThickness, 51);
    expect(font.bbox, (xMin: -978, yMin: -1641, xMax: 3072, yMax: 2627));
  });

  test('missing tables give null', () {
    // Latin Modern Math with its OS/2, post and head tables renamed away.
    final bytes = Uint8List.fromList(MathFont.latinModern.font.bytes);
    final d = ByteData.sublistView(bytes);
    for (var i = 0; i < d.getUint16(4); i++) {
      final rec = 12 + i * 16;
      final tag = String.fromCharCodes(bytes.sublist(rec, rec + 4));
      if (tag == 'OS/2' || tag == 'post' || tag == 'head') {
        bytes[rec] = 0x7A; // 'z…'
      }
    }
    final font = OpenTypeFont.parse(bytes);
    expect(font.typoAscender, isNull);
    expect(font.typoDescender, isNull);
    expect(font.typoLineGap, isNull);
    expect(font.winAscent, isNull);
    expect(font.winDescent, isNull);
    expect(font.fsSelection, isNull);
    expect(font.useTypoMetrics, isNull);
    expect(font.fsType, isNull);
    expect(font.weightClass, isNull);
    expect(font.underlinePosition, isNull);
    expect(font.underlineThickness, isNull);
    expect(font.isFixedPitch, isNull);
    expect(font.macStyle, isNull);
    expect(font.bbox, isNull);
    expect(font.lineGap, 200); // hhea is still there
  });

  test('kern format 0 pairs', () {
    final font = OpenTypeFont.parse(
      _fontWithKern([
        // Horizontal format 0: (1, 2) -50, (1, 3) 20, (4, 2) -7.
        _kernSubtable(0x0001, [(1, 2, -50), (1, 3, 20), (4, 2, -7)]),
        // Vertical, minimum and cross-stream subtables are skipped.
        _kernSubtable(0x0000, [(1, 2, 999)]),
        _kernSubtable(0x0003, [(1, 2, 999)]),
        _kernSubtable(0x0005, [(1, 2, 999)]),
        // A second horizontal subtable adds up.
        _kernSubtable(0x0001, [(1, 2, -5)]),
      ]),
    );
    expect(font.kernPair(1, 2), -55);
    expect(font.kernPair(1, 3), 20);
    expect(font.kernPair(4, 2), -7);
    expect(font.kernPair(2, 1), 0);
  });
}

/// A `kern` version 0 subtable with [coverage] and format 0 [pairs].
Uint8List _kernSubtable(int coverage, List<(int, int, int)> pairs) {
  final d = ByteData(14 + pairs.length * 6)
    ..setUint16(0, 0)
    ..setUint16(2, 14 + pairs.length * 6)
    ..setUint16(4, coverage)
    ..setUint16(6, pairs.length);
  for (final (i, (l, r, v)) in pairs.indexed) {
    d
      ..setUint16(14 + i * 6, l)
      ..setUint16(16 + i * 6, r)
      ..setInt16(18 + i * 6, v);
  }
  return d.buffer.asUint8List();
}

/// A font file with nothing but a `kern` table of [subtables] (enough for
/// the parser's table directory).
Uint8List _fontWithKern(List<Uint8List> subtables) {
  final kern = BytesBuilder()..add([0, 0, 0, subtables.length]);
  for (final s in subtables) {
    kern.add(s);
  }
  final table = kern.takeBytes();
  final out = ByteData(28 + table.length)
    ..setUint32(0, 0x00010000)
    ..setUint16(4, 1)
    ..setUint32(12, 0x6B65726E) // 'kern'
    ..setUint32(20, 28)
    ..setUint32(24, table.length);
  final bytes = out.buffer.asUint8List()..setAll(28, table);
  return bytes;
}
