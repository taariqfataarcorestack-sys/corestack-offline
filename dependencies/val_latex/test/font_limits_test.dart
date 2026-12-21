/// Damaged or hostile font data must not make shaping or outline loading
/// run for an unbounded time: lookup indices past the lookup list,
/// multiple substitutions that keep growing the buffer, contextual lookups
/// that call themselves, extension cycles, a reverse substitution mixed
/// into a forward lookup, composite glyph cycles / fan-out, and CFF
/// subroutines that fan out. Found by fuzzing corrupt fonts.
library;

import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:val_latex/src/font/cff.dart';
import 'package:val_latex/src/font/glyf.dart';
import 'package:val_latex/src/font/ot_layout.dart';
import 'package:val_latex/src/font/path.dart';
import 'package:val_latex/src/font/reader.dart';

/// Big-endian byte writer.
final class _W {
  final b = BytesBuilder();
  int get length => b.length;
  void u8(int v) => b.addByte(v & 0xFF);
  void u16(int v) => b.add([(v >> 8) & 0xFF, v & 0xFF]);
  void u32(int v) => b
    ..addByte((v >> 24) & 0xFF)
    ..addByte((v >> 16) & 0xFF)
    ..addByte((v >> 8) & 0xFF)
    ..addByte(v & 0xFF);
  void tag(String t) => b.add(t.codeUnits);
  void bytes(List<int> v) => b.add(v);
  Uint8List done() => b.toBytes();
}

/// Coverage format 1 of [glyphs].
List<int> _coverage(List<int> glyphs) {
  final w = _W()
    ..u16(1)
    ..u16(glyphs.length);
  glyphs.forEach(w.u16);
  return w.done();
}

/// A GSUB / GPOS table: script `DFLT`, one feature [feature] listing
/// [featureLookups], and [lookups] (each type, flag and subtables).
Uint8List _layoutTable(
  String feature,
  List<int> featureLookups,
  List<(int, List<List<int>>)> lookups,
) {
  // ScriptList: DFLT → default LangSys with feature 0.
  final script = _W()
    ..u16(1)
    ..tag('DFLT')
    ..u16(8) // Script at 8 from the ScriptList
    // Script: default LangSys at 4, no others.
    ..u16(4)
    ..u16(0)
    // LangSys
    ..u16(0)
    ..u16(0xFFFF)
    ..u16(1)
    ..u16(0);
  final featureList = _W()
    ..u16(1)
    ..tag(feature)
    ..u16(8)
    ..u16(0)
    ..u16(featureLookups.length);
  featureLookups.forEach(featureList.u16);
  final lookupList = _W()..u16(lookups.length);
  final bodies = <Uint8List>[];
  var at = 2 + lookups.length * 2;
  for (final (type, subtables) in lookups) {
    lookupList.u16(at);
    final l = _W()
      ..u16(type)
      ..u16(0)
      ..u16(subtables.length);
    var st = 6 + subtables.length * 2;
    for (final s in subtables) {
      l.u16(st);
      st += s.length;
    }
    for (final s in subtables) {
      l.bytes(s);
    }
    bodies.add(l.done());
    at += bodies.last.length;
  }
  for (final body in bodies) {
    lookupList.bytes(body);
  }
  final s = script.done(), f = featureList.done();
  return (_W()
        ..u32(0x00010000)
        ..u16(10)
        ..u16(10 + s.length)
        ..u16(10 + s.length + f.length)
        ..bytes(s)
        ..bytes(f)
        ..bytes(lookupList.done()))
      .done();
}

OtLayout _gsub(Uint8List table) => OtLayout(FontReader(table), gsub: 0);

List<ShapeGlyph> _buffer(int n, [int glyph = 1]) => [
  for (var i = 0; i < n; i++) ShapeGlyph(glyph, i),
];

/// Multiple substitution (GSUB 2) of [glyph] by [count] copies of itself.
List<int> _multiple(int glyph, int count) {
  final cov = _coverage([glyph]);
  final w = _W()
    ..u16(1)
    ..u16(8 + 2 + count * 2) // coverage after the sequence
    ..u16(1)
    ..u16(8) // sequence
    ..u16(count);
  for (var k = 0; k < count; k++) {
    w.u16(glyph);
  }
  return [...w.done(), ...cov];
}

/// Context substitution format 3 (GSUB 5) on [glyph] running [lookups]
/// at it.
List<int> _context(int glyph, List<int> lookups) {
  final w = _W()
    ..u16(3)
    ..u16(1)
    ..u16(lookups.length)
    ..u16(6 + 2 + lookups.length * 4);
  for (final l in lookups) {
    w
      ..u16(0)
      ..u16(l);
  }
  return [
    ...w.done(),
    ..._coverage([glyph]),
  ];
}

/// Extension (GSUB 7) of a [type] subtable [inner].
List<int> _extension(int type, List<int> inner) => [
  ...(_W()
        ..u16(1)
        ..u16(type)
        ..u32(8))
      .done(),
  ...inner,
];

void main() {
  group('GSUB work limits', () {
    test('lookup indices past the lookup list are skipped', () {
      final table = _layoutTable(
        'ccmp',
        [0, 4915, 65535],
        [
          (2, [_multiple(1, 1)]),
        ],
      );
      expect(_gsub(table).lookups(false, const ['DFLT'], const ['ccmp']), [
        (0, 'ccmp'),
      ]);
    });

    test('multiple substitutions cannot grow the buffer without end', () {
      // 20 lookups each turning glyph 1 into 8 copies: 8^20 glyphs.
      final table = _layoutTable(
        'ccmp',
        [for (var i = 0; i < 20; i++) i],
        [
          for (var i = 0; i < 20; i++) (2, [_multiple(1, 8)]),
        ],
      );
      final b = _buffer(3);
      final watch = Stopwatch()..start();
      _gsub(table).substitute(b, const ['DFLT'], const ['ccmp']);
      expect(b.length, lessThanOrEqualTo(16384));
      expect(b.length, greaterThan(3)); // the first lookups did apply
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
    });

    test('a contextual lookup calling itself is bounded', () {
      // Lookup 0 applies lookup 0 twice at its glyph: 2^nesting calls.
      final table = _layoutTable(
        'ccmp',
        [0],
        [
          (
            5,
            [
              _context(1, [0, 0]),
            ],
          ),
        ],
      );
      final b = _buffer(4);
      final watch = Stopwatch()..start();
      _gsub(table).substitute(b, const ['DFLT'], const ['ccmp']);
      expect(b.map((g) => g.id), everyElement(1));
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
    });

    test('nested lookups that add glyphs are bounded', () {
      // Lookup 0 runs lookup 1 (glyph 1 → 1 1) and itself, again and again.
      final table = _layoutTable(
        'ccmp',
        [0],
        [
          (
            5,
            [
              _context(1, [1, 0, 0]),
            ],
          ),
          (2, [_multiple(1, 2)]),
        ],
      );
      final b = _buffer(2);
      final watch = Stopwatch()..start();
      _gsub(table).substitute(b, const ['DFLT'], const ['ccmp']);
      expect(b.length, lessThanOrEqualTo(16384));
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
    });

    test('an extension wrapping an extension does not recurse', () {
      // The extension's subtable is the extension itself.
      final ext =
          (_W()
                ..u16(1)
                ..u16(7)
                ..u32(0))
              .done();
      final table = _layoutTable(
        'ccmp',
        [0],
        [
          (7, [ext]),
        ],
      );
      final b = _buffer(3);
      _gsub(table).substitute(b, const ['DFLT'], const ['ccmp']);
      expect(b.map((g) => g.id), [1, 1, 1]);
    });

    test('a reverse substitution in a forward lookup moves on', () {
      // An extension lookup whose first subtable is a single substitution
      // and second a reverse chaining one (GSUB 8), which does not move.
      final single =
          (_W()
                ..u16(1)
                ..u16(6)
                ..u16(0))
              .done();
      final reverse =
          (_W()
                ..u16(1)
                ..u16(12) // coverage
                ..u16(0) // backtrack
                ..u16(0) // lookahead
                ..u16(1)
                ..u16(1))
              .done();
      final table = _layoutTable(
        'ccmp',
        [0],
        [
          (
            7,
            [
              _extension(1, [
                ...single,
                ..._coverage([9]),
              ]),
              _extension(8, [
                ...reverse,
                ..._coverage([1]),
              ]),
            ],
          ),
        ],
      );
      final b = _buffer(3);
      final watch = Stopwatch()..start();
      _gsub(table).substitute(b, const ['DFLT'], const ['ccmp']);
      expect(b.map((g) => g.id), [1, 1, 1]);
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
    });
  });

  group('glyf composites', () {
    /// glyf + loca (long offsets) of [glyphs] (raw glyph data each).
    (Uint8List, int) font(List<List<int>> glyphs) {
      final w = _W();
      var at = 0;
      for (final g in glyphs) {
        w.u32(at);
        at += g.length;
      }
      w.u32(at);
      final glyfOffset = w.length;
      for (final g in glyphs) {
        w.bytes(g);
      }
      return (w.done(), glyfOffset);
    }

    /// A composite glyph of [components] (glyph ids), each moved by 1.
    List<int> composite(List<int> components) {
      final w = _W()
        ..u16(0xFFFF)
        ..u16(0)
        ..u16(0)
        ..u16(0)
        ..u16(0);
      for (var i = 0; i < components.length; i++) {
        final more = i < components.length - 1 ? 0x20 : 0;
        w
          ..u16(0x1 | 0x2 | more)
          ..u16(components[i])
          ..u16(1)
          ..u16(0);
      }
      return w.done();
    }

    /// A triangle.
    final simple =
        (_W()
              ..u16(1)
              ..u16(0)
              ..u16(0)
              ..u16(10)
              ..u16(10)
              ..u16(2) // endPts
              ..u16(0) // instructions
              ..bytes([1, 1, 1])
              ..u16(0)
              ..u16(10)
              ..u16(0)
              ..u16(0)
              ..u16(0)
              ..u16(10))
            .done();

    GlyfOutlines outlines(List<List<int>> glyphs) {
      final (bytes, glyf) = font(glyphs);
      return GlyfOutlines(
        FontReader(bytes),
        glyfOffset: glyf,
        locaOffset: 0,
        glyphCount: glyphs.length,
        longOffsets: true,
      );
    }

    int contours(GlyphPath p) => p.commands.whereType<MoveTo>().length;

    test('a composite containing itself is drawn once', () {
      final o = outlines([
        composite([0, 1, 0, 1]),
        simple,
      ]);
      expect(contours(o.outline(0)), 2);
    });

    test('composites fanning out are bounded', () {
      // Glyph i is 40 copies of glyph i+1 (8 levels): 40^8 triangles.
      final o = outlines([
        for (var i = 0; i < 8; i++) composite(List.filled(40, i + 1)),
        simple,
      ]);
      final watch = Stopwatch()..start();
      final n = contours(o.outline(0));
      expect(n, lessThanOrEqualTo(GlyfOutlines.maxComponents));
      expect(n, greaterThan(0));
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
    });
  });

  test('CFF subroutines fanning out are bounded', () {
    final watch = Stopwatch()..start();
    expect(
      () => CffFont(FontReader(fanOutCff()), 0).outline(0),
      throwsA(isA<FontFormatException>()),
    );
    expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
  });
}

/// A CFF table whose glyph 0 calls global subroutine 0, and subroutine i
/// calls subroutine i+1 [fanOut] times (9 levels, within the nesting
/// limit of 10): fanOut^9 calls.
Uint8List fanOutCff({int fanOut = 30}) {
  List<int> index(List<List<int>> items) {
    final w = _W()..u16(items.length);
    if (items.isEmpty) return w.done();
    w.u8(4);
    var at = 1;
    w.u32(at);
    for (final i in items) {
      at += i.length;
      w.u32(at);
    }
    for (final i in items) {
      w.bytes(i);
    }
    return w.done();
  }

  // Global subroutine numbers are biased by -107 (fewer than 1240).
  int operand(int subr) => subr - 107 + 139;
  final subrs = [
    for (var i = 0; i < 9; i++)
      [
        for (var k = 0; k < fanOut; k++) ...[operand(i + 1), 29],
        11,
      ],
    [11],
  ];
  final header = [1, 0, 4, 1];
  final name = index([
    [0x41],
  ]);
  final strings = index(const []);
  final globals = index(subrs);
  // The top DICT holds the CharStrings offset as a 5-byte integer.
  List<int> top(int charStrings) => [
    29,
    (charStrings >> 24) & 0xFF,
    (charStrings >> 16) & 0xFF,
    (charStrings >> 8) & 0xFF,
    charStrings & 0xFF,
    17,
  ];
  final topIndexLength = index([top(0)]).length;
  final charStringsAt =
      header.length +
      name.length +
      topIndexLength +
      strings.length +
      globals.length;
  final charStrings = index([
    [operand(0), 29, 14],
  ]);
  return Uint8List.fromList([
    ...header,
    ...name,
    ...index([top(charStringsAt)]),
    ...strings,
    ...globals,
    ...charStrings,
  ]);
}
