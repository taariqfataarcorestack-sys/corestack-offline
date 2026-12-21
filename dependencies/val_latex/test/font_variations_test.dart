@TestOn('vm')
library;

import 'dart:io';

import 'package:test/test.dart';
import 'package:val_latex/advanced.dart';
import 'package:val_latex/src/font/ot_layout.dart';

// Variable fonts against HarfBuzz 14.5 (`hb-shape --show-extents
// --variations=…`): advances, glyph extents and GPOS positions of a Noto
// Sans subset at several instances, and Recursive's feature variations.
// `NotoSans-VF.ttf` varies its advances with `HVAR`;
// `NotoSans-VF-noHVAR.ttf` is the same font without it, so advances
// come from the gvar phantom points. CFF2 outlines, avar 2.0 and MATH
// variations have fixtures of their own. See
// test/fonts/variable/README.md.
void main() {
  const dir = 'test/fonts/variable';
  OpenTypeFont load(String name) =>
      OpenTypeFont.parse(File('$dir/$name.ttf').readAsBytesSync());

  // A V T o space f i q U+0301 é %: simple glyphs, composites (é and the
  // combining acute) and an empty glyph.
  const text = [
    0x41,
    0x56,
    0x54,
    0x6F,
    0x20,
    0x66,
    0x69,
    0x71,
    0x301,
    0xE9,
    0x25,
  ];
  // hb-shape --features=-kern,-liga,-mark,-mkmk,-ccmp --show-extents:
  // advance, then extents (x bearing, y bearing, width, height).
  const harfBuzz = <String, List<(int, int, int, int, int)>>{
    '': [
      (639, 0, 717, 638, -717),
      (600, 0, 714, 600, -714),
      (556, 10, 714, 535, -714),
      (605, 55, 546, 496, -556),
      (260, 0, 0, 0, 0),
      (344, 15, 765, 372, -765),
      (258, 78, 737, 103, -737),
      (615, 55, 546, 475, -786),
      (0, -325, 766, 201, -160),
      (564, 55, 766, 458, -776),
      (831, 49, 724, 733, -734),
    ],
    'wght=700': [
      (692, 0, 717, 692, -717),
      (650, 0, 714, 650, -714),
      (577, 19, 714, 539, -714),
      (625, 47, 556, 530, -566),
      (260, 0, 0, 0, 0),
      (387, 20, 765, 412, -765),
      (299, 68, 761, 164, -761),
      (632, 47, 556, 512, -796),
      (0, -364, 766, 285, -160),
      (597, 47, 766, 504, -776),
      (902, 30, 724, 842, -733),
    ],
    'wght=100,wdth=62.5': [
      (377, 0, 714, 377, -714),
      (366, 0, 714, 366, -714),
      (336, 7, 714, 321, -714),
      (403, 46, 537, 311, -547),
      (188, 0, 0, 0, 0),
      (211, 10, 765, 226, -765),
      (177, 65, 724, 51, -724),
      (422, 46, 537, 306, -769),
      (0, -235, 763, 141, -157),
      (380, 47, 763, 287, -773),
      (572, 46, 724, 481, -733),
    ],
    'wght=550,wdth=80': [
      (562, 0, 715, 562, -715),
      (537, 0, 714, 537, -714),
      (474, 13, 714, 447, -714),
      (529, 44, 551, 441, -561),
      (216, 0, 0, 0, 0),
      (313, 12, 765, 336, -765),
      (248, 63, 749, 123, -749),
      (542, 44, 551, 429, -791),
      (0, -325, 766, 221, -160),
      (498, 45, 766, 411, -776),
      (778, 38, 724, 703, -733),
    ],
  };

  Map<String, double> parse(String settings) => {
    for (final s in settings.split(',').where((s) => s.isNotEmpty))
      s.split('=')[0]: double.parse(s.split('=')[1]),
  };

  // HarfBuzz's extents bound every outline point, control points too.
  (int, int, int, int) extents(GlyphPath path) {
    var x0 = double.infinity, y0 = double.infinity;
    var x1 = double.negativeInfinity, y1 = double.negativeInfinity;
    void add(double x, double y) {
      if (x < x0) x0 = x;
      if (x > x1) x1 = x;
      if (y < y0) y0 = y;
      if (y > y1) y1 = y;
    }

    for (final c in path.commands) {
      switch (c) {
        case MoveTo(:final x, :final y) || LineTo(:final x, :final y):
          add(x, y);
        case QuadTo():
          add(c.cx, c.cy);
          add(c.x, c.y);
        case CubicTo():
          add(c.c1x, c.c1y);
          add(c.c2x, c.c2y);
          add(c.x, c.y);
        case ClosePath():
      }
    }
    if (x0.isInfinite) return (0, 0, 0, 0);
    return (x0.round(), y1.round(), (x1 - x0).round(), (y0 - y1).round());
  }

  // Registers a test per instance: [font]'s advances and outline extents
  // for [text] against hb-shape's.
  void matchHarfBuzz(
    OpenTypeFont font,
    List<int> text,
    Map<String, List<(int, int, int, int, int)>> harfBuzz,
  ) {
    for (final MapEntry(key: settings, value: want) in harfBuzz.entries) {
      test('advances and extents at "$settings"', () {
        final f = font.instance(parse(settings));
        for (var i = 0; i < text.length; i++) {
          final g = f.glyphForCodePoint(text[i]);
          final (advance, x, y, w, h) = want[i];
          expect(f.advance(g), advance, reason: 'advance of U+${text[i]}');
          final (gx, gy, gw, gh) = extents(f.outline(g));
          for (final (got, hb) in [(gx, x), (gy, y), (gw, w), (gh, h)]) {
            expect(got, closeTo(hb, 1), reason: 'extents of U+${text[i]}');
          }
        }
      });
    }
  }

  for (final name in ['NotoSans-VF', 'NotoSans-VF-noHVAR']) {
    group(name, () => matchHarfBuzz(load(name), text, harfBuzz));
  }

  test('axes, named instances and avar-mapped coordinates', () {
    final font = load('NotoSans-VF');
    expect([for (final a in font.axes) a.tag], ['wght', 'wdth']);
    final wght = font.axes.first;
    expect((wght.minValue, wght.defaultValue, wght.maxValue), (100, 400, 900));
    expect(wght.name, 'Weight');
    expect(font.namedInstances.map((i) => i.name), contains('Bold'));
    expect(
      font.namedInstances.firstWhere((i) => i.name == 'Bold').coordinates,
      {'wght': 700, 'wdth': 100},
    );
    // fontTools' normalizeLocation and avar piecewiseLinearMap, in 2.14.
    expect(font.instance({'wght': 700}).normalizedCoordinates, [
      0.6099853515625,
      0,
    ]);
    expect(font.instance({'wght': 550, 'wdth': 80}).normalizedCoordinates, [
      0.27996826171875,
      -0.566650390625,
    ]);
    expect(font.instance({'wght': 250, 'wdth': 70}).normalizedCoordinates, [
      -0.6484375,
      -0.82000732421875,
    ]);
    // Clamped to the axis; unknown tags ignored.
    expect(font.instance({'wght': 2000, 'XXXX': 3}).normalizedCoordinates, [
      1,
      0,
    ]);
    expect(font.instance({'wght': 2000}).variations, {
      'wght': 900,
      'wdth': 100,
    });
  });

  test('the default instance is the font itself, unchanged', () {
    final font = load('NotoSans-VF');
    expect(font.instance(const {}), same(font));
    expect(font.instance({'wght': 400, 'wdth': 100}), same(font));
    expect(font.normalizedCoordinates, isEmpty);
    expect(font.instance({'wght': 700}), same(font.instance({'wght': 700})));
    expect(
      font.instance({'wght': 700}).instance({'wdth': 80}),
      same(font.instance({'wdth': 80})),
    );
    // A font that does not vary has no axes and no other instances.
    final plain = OpenTypeFont.parse(
      File('test/fonts/NotoSans-Regular.ttf').readAsBytesSync(),
    );
    expect(plain.axes, isEmpty);
    expect(plain.instance({'wght': 700}), same(plain));
    expect(
      MathFont.latinModern.instance({'wght': 700}),
      same(MathFont.latinModern),
    );
  });

  test('MathFont instances: metrics follow the axes', () {
    final bytes = File('$dir/NotoSans-VF.ttf').readAsBytesSync();
    final regular = MathFont.symbols(bytes);
    final bold = MathFont.symbols(bytes, variations: {'wght': 700});
    expect(bold.variations, {'wght': 700, 'wdth': 100});
    expect(
      regular.instance({'wght': 700}),
      same(regular.instance({'wght': 700})),
    );
    expect(bold.instance(const {}), same(bold.instance({'wght': 400})));
    final a = regular.glyph(0x41);
    expect(regular.metrics(a).advance, closeTo(639 / 1000, 1e-9));
    expect(bold.metrics(a).advance, closeTo(692 / 1000, 1e-9));
    expect(bold.metrics(a).right, closeTo(692 / 1000, 1e-3));
    // MVAR: the x-height grows with the weight.
    expect(bold.xHeight, greaterThan(regular.xHeight));
    expect(
      () => MathFont.fromBytes(bytes, variations: {'wght': 700}),
      throwsA(isA<FontFormatException>()),
    );
  });

  // Shapes Latin [text] with the font's own layout tables (the default
  // features); rows as hb-shape's: glyph, x from the run start, y down.
  List<(int, int, int)> shape(OpenTypeFont f, List<int> text) {
    final b = [
      for (var i = 0; i < text.length; i++)
        ShapeGlyph(f.glyphForCodePoint(text[i]), i),
    ];
    const latin = ['latn'];
    f.layout
      ..substitute(b, latin, const ['ccmp', 'locl', 'rlig'])
      ..substitute(b, latin, const ['liga', 'clig', 'calt'])
      ..position(b, latin, const ['kern', 'mark', 'mkmk'], f.advance);
    final pen = <int>[];
    var x = 0;
    for (final g in b) {
      pen.add(x);
      x += g.advance;
    }
    (int, int) origin(int i) {
      final g = b[i];
      if (g.attachedTo < 0) return (pen[i] + g.dx, g.dy);
      final (bx, by) = origin(g.attachedTo);
      return (bx + g.dx, by + g.dy);
    }

    return [
      for (var i = 0; i < b.length; i++) (b[i].id, origin(i).$1, -origin(i).$2),
    ];
  }

  test('GPOS variations: kerning and mark anchors', () {
    final font = load('NotoSans-VF');
    // hb-shape: V-T and T-o kern and the acute's anchor on q vary.
    const harfBuzz = <String, List<(int, int, int)>>{
      '': [
        (3, 0, 0),
        (5, 599, 0),
        (4, 1199, 0),
        (10, 1685, 0),
        (1, 2290, 0),
        (16, 2550, 0),
        (11, 3152, 0),
        (20, 3732, 0),
        (14, 3767, 0),
        (2, 4331, 0),
      ],
      'wght=700': [
        (3, 0, 0),
        (5, 652, 0),
        (4, 1302, 0),
        (10, 1809, 0),
        (1, 2434, 0),
        (16, 2694, 0),
        (11, 3379, 0),
        (20, 3979, 0),
        (14, 4011, 0),
        (2, 4608, 0),
      ],
      'wght=100,wdth=62.5': [
        (3, 0, 0),
        (5, 373, 0),
        (4, 739, 0),
        (10, 1033, 0),
        (1, 1436, 0),
        (16, 1624, 0),
        (11, 2003, 0),
        (20, 2409, 0),
        (14, 2425, 0),
        (2, 2805, 0),
      ],
      'wght=550,wdth=80': [
        (3, 0, 0),
        (5, 542, 0),
        (4, 1079, 0),
        (10, 1499, 0),
        (1, 2028, 0),
        (16, 2244, 0),
        (11, 2804, 0),
        (20, 3333, 0),
        (14, 3346, 0),
        (2, 3844, 0),
      ],
    };
    // A V T o space f i q U+0301 é %, the "fi" a ligature.
    const text = [0x41, 0x56, 0x54, 0x6F, 0x20, 0x66, 0x69, 0x71, 0x301];
    for (final MapEntry(key: settings, value: want) in harfBuzz.entries) {
      expect(
        shape(font.instance(parse(settings)), [...text, 0xE9, 0x25]),
        want,
        reason: settings,
      );
    }
  });

  test('feature variations: Recursive picks its rvrn alternates', () {
    final font = load('Recursive');
    // hb-shape for "al": glyphs and positions. At the default (CRSV 0.5)
    // l already takes its sans form; slnt −15 makes a italic, MONO 1 a
    // monospaced l.
    const harfBuzz = <String, List<(int, int, int)>>{
      '': [(1, 0, 0), (6, 600, 0)],
      'slnt=-15': [(3, 0, 0), (6, 600, 0)],
      'slnt=-15,MONO=1': [(3, 0, 0), (4, 600, 0)],
      'CRSV=1': [(3, 0, 0), (6, 600, 0)],
      'slnt=-7,wght=800': [(1, 0, 0), (6, 600, 0)],
    };
    for (final MapEntry(key: settings, value: want) in harfBuzz.entries) {
      expect(
        shape(font.instance(parse(settings)), const [0x61, 0x6C]),
        want,
        reason: settings,
      );
    }
  });

  test('the math lookups (GsubTable) follow feature variations too', () {
    final font = load('Recursive');
    // Glyph 1 is the upright a, glyph 3 its italic form (as above).
    expect(font.gsub!.feature('rvrn')[1], isNull);
    expect(font.instance(parse('slnt=-15')).gsub!.feature('rvrn')[1], [3]);
  });

  // CFF2: Source Serif 4 (three font DICTs picked by FDSelect format 3)
  // and Source Sans 3 (local subroutines, two item variation data chosen
  // by vsindex), renamed subsets; hb-shape's advances and extents (which
  // bound every outline point, control points too).
  group('CFF2 Source Serif 4', () {
    final font = OpenTypeFont.parse(
      File('$dir/CFF2-Serif.otf').readAsBytesSync(),
    );
    test('the CFF2 outlines are read', () {
      expect(font.tableTags, contains('CFF2'));
      expect(font.tableTags, isNot(contains('CFF ')));
    });
    matchHarfBuzz(font, 'AVTofiqé%gx&@Rk'.runes.toList(), const {
      '': [
        (664, 5, 675, 648, -675),
        (674, 15, 670, 650, -677),
        (604, 20, 670, 564, -670),
        (549, 45, 488, 459, -501),
        (354, 34, 750, 392, -750),
        (298, 29, 717, 238, -717),
        (557, 45, 488, 511, -728),
        (510, 45, 758, 424, -771),
        (880, 45, 680, 790, -705),
        (518, 36, 488, 459, -728),
        (526, 10, 475, 506, -475),
        (720, 27, 685, 648, -698),
        (835, 36, 660, 764, -815),
        (651, 44, 670, 593, -680),
        (547, 25, 740, 522, -740),
      ],
      'wght=900': [
        (680, 10, 652, 655, -652),
        (656, 5, 652, 651, -652),
        (646, 20, 652, 606, -652),
        (572, 22, 503, 528, -519),
        (365, 17, 731, 455, -731),
        (324, 17, 734, 290, -734),
        (594, 22, 503, 562, -725),
        (526, 22, 784, 484, -800),
        (888, 29, 662, 830, -697),
        (553, 7, 506, 541, -728),
        (563, 10, 487, 543, -487),
        (721, 22, 664, 682, -680),
        (913, 53, 652, 809, -804),
        (696, 28, 652, 668, -668),
        (619, 20, 721, 597, -721),
      ],
      'wght=200,opsz=60': [
        (614, 8, 688, 598, -688),
        (614, 8, 676, 598, -688),
        (556, 24, 676, 508, -676),
        (480, 48, 460, 384, -472),
        (316, 36, 760, 334, -760),
        (264, 36, 677, 188, -677),
        (504, 48, 460, 436, -724),
        (440, 48, 705, 348, -717),
        (780, 33, 683, 715, -703),
        (468, 40, 460, 400, -724),
        (452, 12, 448, 428, -448),
        (668, 48, 688, 584, -700),
        (812, 32, 664, 748, -820),
        (608, 48, 676, 548, -678),
        (488, 40, 748, 440, -748),
      ],
      'wght=650,opsz=8': [
        (752, 16, 663, 720, -663),
        (744, 15, 661, 717, -663),
        (695, 26, 661, 643, -661),
        (631, 42, 526, 547, -540),
        (396, 35, 732, 453, -732),
        (368, 34, 753, 299, -753),
        (663, 42, 526, 595, -748),
        (568, 42, 784, 492, -798),
        (1035, 24, 671, 986, -699),
        (627, 26, 538, 572, -770),
        (642, 22, 512, 598, -512),
        (769, 29, 677, 699, -691),
        (896, 32, 660, 833, -839),
        (761, 30, 661, 709, -671),
        (671, 30, 720, 623, -720),
      ],
      'opsz=33': [
        (647, 7, 676, 629, -676),
        (654, 14, 670, 630, -677),
        (593, 23, 670, 547, -670),
        (533, 45, 480, 444, -493),
        (343, 33, 751, 383, -751),
        (290, 30, 703, 230, -703),
        (543, 45, 480, 494, -726),
        (493, 44, 747, 407, -760),
        (852, 39, 679, 774, -703),
        (505, 33, 480, 449, -726),
        (504, 8, 468, 488, -468),
        (706, 26, 685, 635, -698),
        (831, 34, 660, 764, -815),
        (637, 42, 670, 582, -679),
        (534, 27, 741, 505, -741),
      ],
    });
  });

  group('CFF2 Source Sans 3', () {
    final font = OpenTypeFont.parse(
      File('$dir/CFF2-Sans.otf').readAsBytesSync(),
    );
    matchHarfBuzz(font, 'Aaxjq2ß(+=Œ&g'.runes.toList(), const {
      '': [
        (520, 10, 660, 500, -660),
        (486, 60, 490, 344, -502),
        (392, 14, 478, 364, -478),
        (222, -30, 670, 172, -904),
        (540, 54, 490, 390, -712),
        (472, 40, 652, 386, -652),
        (530, 96, 732, 404, -744),
        (270, 90, 730, 150, -904),
        (472, 34, 548, 404, -436),
        (472, 34, 444, 404, -228),
        (828, 56, 660, 726, -660),
        (562, 38, 672, 512, -684),
        (480, 54, 490, 416, -724),
      ],
      'wght=900': [
        (584, -10, 650, 604, -650),
        (536, 38, 512, 444, -524),
        (540, 14, 500, 512, -500),
        (290, -56, 734, 296, -922),
        (580, 36, 512, 486, -688),
        (540, 32, 646, 464, -646),
        (654, 58, 706, 570, -718),
        (360, 68, 736, 240, -916),
        (540, 34, 570, 472, -480),
        (540, 34, 510, 472, -360),
        (880, 44, 650, 782, -650),
        (690, 22, 662, 648, -674),
        (546, 30, 512, 500, -718),
      ],
      'wght=437': [
        (546, 2, 656, 542, -656),
        (507, 50, 499, 386, -511),
        (453, 14, 487, 425, -487),
        (250, -41, 696, 223, -911),
        (556, 47, 499, 429, -702),
        (500, 37, 650, 418, -650),
        (581, 80, 721, 473, -733),
        (307, 81, 732, 187, -908),
        (500, 34, 557, 432, -454),
        (500, 34, 471, 432, -282),
        (849, 51, 656, 749, -656),
        (615, 31, 668, 568, -680),
        (507, 44, 499, 451, -721),
      ],
      'wght=600': [
        (558, -2, 654, 562, -654),
        (516, 46, 503, 405, -515),
        (481, 14, 491, 453, -491),
        (263, -46, 708, 247, -914),
        (564, 43, 503, 448, -697),
        (513, 35, 648, 433, -648),
        (604, 73, 716, 504, -728),
        (324, 77, 734, 204, -912),
        (513, 34, 561, 445, -462),
        (513, 34, 484, 445, -308),
        (859, 49, 654, 759, -654),
        (639, 28, 666, 594, -678),
        (520, 40, 503, 466, -720),
      ],
    });
  });

  test('CFF2 instances keep their own outlines', () {
    final font = OpenTypeFont.parse(
      File('$dir/CFF2-Sans.otf').readAsBytesSync(),
    );
    final g = font.glyphForCodePoint(0x61);
    final bold = font.instance({'wght': 900});
    expect(bold.outline(g).bounds.yMax, 512);
    expect(font.outline(g).bounds.yMax, 490);
    expect(font.instance({'wght': 900}).outline(g), same(bold.outline(g)));
  });

  group('avar 2.0', () {
    // hb-shape --variations=…: advances and extents follow the
    // avar 2-mapped coordinates (the weight lightens at narrow widths,
    // the width grows with the weight).
    const harfBuzz = <String, List<(int, int, int, int, int)>>{
      '': [
        (639, 0, 717, 638, -717),
        (600, 0, 714, 600, -714),
        (605, 55, 546, 496, -556),
        (831, 49, 724, 733, -734),
      ],
      'wght=700': [
        (692, 0, 717, 692, -717),
        (650, 0, 714, 650, -714),
        (625, 47, 556, 530, -566),
        (902, 30, 724, 842, -733),
      ],
      'wght=900': [
        (726, 0, 717, 726, -717),
        (694, 0, 714, 694, -714),
        (637, 42, 563, 552, -573),
        (948, 18, 724, 911, -732),
      ],
      'wdth=62.5': [
        (437, 0, 714, 437, -714),
        (427, 0, 714, 427, -714),
        (437, 43, 545, 352, -555),
        (647, 41, 724, 566, -733),
      ],
      'wght=900,wdth=62.5': [
        (584, 0, 714, 584, -714),
        (566, 0, 714, 566, -714),
        (527, 35, 561, 457, -571),
        (838, 25, 724, 787, -732),
      ],
      'wght=250,wdth=70': [
        (428, 0, 714, 428, -714),
        (416, 0, 714, 416, -714),
        (440, 47, 540, 347, -550),
        (630, 46, 724, 539, -733),
      ],
      'wght=550,wdth=80': [
        (562, 0, 715, 562, -715),
        (536, 0, 714, 536, -714),
        (533, 46, 550, 441, -560),
        (773, 40, 724, 693, -733),
      ],
      'wght=100': [
        (577, 0, 716, 577, -716),
        (563, 0, 714, 563, -714),
        (575, 59, 538, 456, -548),
        (793, 59, 724, 675, -734),
      ],
    };
    const text = [0x41, 0x56, 0x6F, 0x25];
    for (final name in ['NotoSans-VF-avar2', 'NotoSans-VF-avar2-nomap']) {
      group(name, () => matchHarfBuzz(load(name), text, harfBuzz));
    }

    test('normalized coordinates as fontTools and HarfBuzz', () {
      // fontTools 4.66 `avar.renormalizeLocation`, in F2DOT14 units;
      // HarfBuzz 14.5 agrees but for its 16.16 segment maps, one unit
      // off at wght=700 and wght=550,wdth=80.
      const want = <String, List<int>>{
        'wght=700': [9994, 2440],
        'wght=900': [16384, 4000],
        'wdth=62.5': [-3000, -16384],
        'wght=900,wdth=62.5': [14584, -13884],
        'wght=250,wdth=70': [-11326, -13997],
        'wght=550,wdth=80': [3077, -8402],
        'wght=100': [-16384, 0],
      };
      for (final name in ['NotoSans-VF-avar2', 'NotoSans-VF-avar2-nomap']) {
        final font = load(name);
        for (final MapEntry(key: settings, value: coords) in want.entries) {
          expect(
            [
              for (final c
                  in font.instance(parse(settings)).normalizedCoordinates)
                c * 16384,
            ],
            coords,
            reason: '$name $settings',
          );
        }
      }
    });
  });

  group('MATH variations', () {
    // NotoSans-VF-MATH.ttf: a MATH table whose values carry VariationIndex
    // device tables into GDEF's item variation store. The values are the
    // MATH defaults plus fontTools' VarStoreInstancer deltas at the
    // F2DOT14 normalized coordinates, rounded (at wght=700 the fraction
    // rule's delta is 30.499; fontTools at its unquantized location
    // 0.61 gets 30.5). HarfBuzz 14.5 does not vary MATH values: it
    // reads the device tables without a variation store. Columns:
    // axisHeight, fractionRuleThickness, superscriptShiftUp,
    // subscriptShiftDown, radicalRuleThickness, italics correction of f,
    // top accent of o, V's top-right kern (first height, first and last
    // kern), T's assembly italics correction.
    const want = <String, List<int>>{
      '': [250, 60, 380, 300, 60, 50, 300, 200, -30, 0, 15],
      'wght=700': [274, 90, 369, 313, 71, 77, 347, 218, -45, -5, 25],
      'wght=100,wdth=62.5': [236, 25, 390, 288, 53, 5, 110, 170, -10, 3, 18],
      'wght=550,wdth=80': [265, 68, 375, 299, 65, 46, 236, 208, -32, -1, 19],
      'wght=900': [290, 110, 350, 322, 73, 95, 360, 230, -54, -9, 32],
      'wght=250,wdth=70': [242, 36, 386, 290, 55, 16, 151, 181, -16, 2, 17],
    };
    final regular = MathFont.fromBytes(
      File('$dir/NotoSans-VF-MATH.ttf').readAsBytesSync(),
    );
    int units(double em) => (em * 1000).round();

    for (final MapEntry(key: settings, value: v) in want.entries) {
      test('values at "$settings"', () {
        final font = regular.instance(parse(settings));
        final f = font.glyph(0x66), o = font.glyph(0x6F);
        final cap = font.glyph(0x56), t = font.glyph(0x54);
        final kern = font.kern(cap)!.topRight!;
        expect([
          units(font.constant('axisHeight')),
          units(font.constant('fractionRuleThickness')),
          units(font.constant('superscriptShiftUp')),
          units(font.constant('subscriptShiftDown')),
          units(font.constant('radicalRuleThickness')),
          units(font.metrics(f).italicCorrection),
          units(font.metrics(o).topAccentAttachment),
          kern.heights.first,
          kern.kerns.first,
          kern.kerns.last,
          units(font.verticalStretch(t)!.italicsCorrection),
        ], v);
        // Values without variation data, or with hinting device tables,
        // stay put.
        expect(units(font.constant('mathLeading')), 150);
        expect(units(font.metrics(font.glyph(0x41)).topAccentAttachment), 320);
        expect(units(font.metrics(cap).italicCorrection), 10);
        expect(kern.heights.last, 500);
        expect(font.kern(cap)!.bottomRight!.kerns, [-20]);
        expect(font.kernAt(cap, MathKernCorner.topRight, v[7] / 1000), -0.01);
        expect(font.constant('scriptPercentScaleDown'), 0.7);
        expect(units(font.minConnectorOverlap), 20);
      });
    }

    test('each instance has its own MATH table', () {
      final bold = regular.instance({'wght': 900});
      expect(bold.font.math, isNot(same(regular.font.math)));
      expect(regular.instance({'wght': 900}), same(bold));
      expect(units(regular.constant('axisHeight')), 250);
      // A symbol font without MATH keeps its empty table at instances.
      final symbols = MathFont.symbols(
        File('$dir/NotoSans-VF.ttf').readAsBytesSync(),
        variations: {'wght': 700},
      );
      expect(symbols.font.math, isNull);
      expect(symbols.kern(symbols.glyph(0x56)), isNull);
      expect(symbols.metrics(symbols.glyph(0x66)).italicCorrection, 0);
    });
  });
}
