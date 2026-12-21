// Characters and constructions the bundled fonts do not cover on their
// own: words in other scripts, text the math font lacks, invisible
// characters, drawn symbols, fallback-font operators and delimiters,
// wide accents, typed radicals, number forms.
import 'dart:math' as math;

import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

MathLayout lay(
  String s, {
  bool display = false,
  MathDirection direction = MathDirection.ltr,
}) => renderLatex(
  s,
  layoutOptions: LayoutOptions(displayMode: display, mathDirection: direction),
);

/// Every item, with the glyphs of text runs.
List<DisplayItem> flat(MathLayout l) => [
  for (final i in l.items) ...[i, if (i is TextItem) ...?i.glyphs],
];

List<TextItem> texts(MathLayout l) => l.items.whereType<TextItem>().toList();

/// The ink height of a delimiter-like item list: top to bottom of glyphs
/// and paths.
double inkHeight(List<DisplayItem> items) {
  var top = double.infinity, bottom = double.negativeInfinity;
  for (final i in items) {
    switch (i) {
      case final GlyphItem g:
        final m = g.font.metrics(g.glyph);
        top = top < g.y - m.height * g.size ? top : g.y - m.height * g.size;
        bottom = bottom > g.y + m.depth * g.size
            ? bottom
            : g.y + m.depth * g.size;
      case final PathItem p:
        for (final c in p.commands) {
          if (c case MoveTo(:final y) || LineTo(:final y)) {
            top = top < y ? top : y;
            bottom = bottom > y ? bottom : y;
          }
        }
      default:
        break;
    }
  }
  return bottom - top;
}

void main() {
  final stix = MathFont.stixTwo;
  const close = 1e-9;

  group('words in other scripts (D1)', () {
    test('a Bengali word is one text run, its vowel sign kept', () {
      final l = lay(r'গতি = \frac{d}{t}');
      expect(texts(l).map((t) => t.text), ['গতি']);
    });

    test('Arabic words in a fraction are one run each', () {
      final l = lay(r'\frac{المسافة}{الزمن}');
      expect(texts(l).map((t) => t.text), ['المسافة', 'الزمن']);
    });

    test('a script on the word goes on the whole word', () {
      final l = lay('गति^2');
      expect(texts(l).map((t) => t.text), ['गति']);
      expect(l.items.whereType<GlyphItem>(), hasLength(1));
    });

    test('Latin and Greek letters stay math letters', () {
      final l = lay(r'x \alpha গ');
      expect(l.items.whereType<GlyphItem>(), hasLength(2));
      expect(texts(l).single.text, 'গ');
    });

    test('Arabic numerals and punctuation are not part of a word', () {
      final l = lay('س،ص');
      expect(texts(l).map((t) => t.text), ['س', '،', 'ص']);
    });

    test('right-to-left math keeps the word whole, laid right to left', () {
      final l = lay(r'س = \frac{المسافة}{الزمن}', direction: MathDirection.rtl);
      final runs = texts(l);
      expect(runs.map((t) => t.text), containsAll(['المسافة', 'الزمن']));
      final sin = runs.firstWhere((t) => t.text == 'س');
      final equals = l.items.whereType<GlyphItem>().single;
      expect(sin.x, greaterThan(equals.x));
    });
  });

  group('pure-Dart text shaping (D2, D3, D17)', () {
    test('a character Latin Modern lacks comes from STIX Two', () {
      for (final s in [r'\text{area in m²}', r'\text{½}', r'\text{Жɔ}']) {
        final run = texts(lay(s)).single;
        expect(run.glyphs, isNotNull, reason: s);
        expect(
          run.glyphs!.whereType<GlyphItem>().any(
            (g) => identical(g.font, stix),
          ),
          isTrue,
          reason: s,
        );
      }
    });

    test('a check mark in text is drawn, the letters kept', () {
      final run = texts(lay('\\text{\u2714\uFE0F ok}')).single;
      expect(run.text, contains('\uFE0F'));
      expect(run.glyphs!.whereType<PathItem>(), hasLength(1));
      expect(run.glyphs!.whereType<GlyphItem>().length, greaterThan(1));
    });

    test('only what no font has is left to the text engine', () {
      final runs = texts(lay(r'\text{ab 😀 cd}'));
      expect(runs.map((t) => t.text), ['ab ', '😀', ' cd']);
      expect(runs.map((t) => t.glyphs == null), [false, true, false]);
    });

    test('accents that compose to letters the fonts lack are drawn', () {
      for (final s in [
        r'\text{\u{e}}',
        r'\text{\c{e}}',
        r'\text{\t{oo}}',
        r'\text{\capitalbreve{e}}',
        r'\text{\newtie{e}}',
      ]) {
        expect(texts(lay(s)).single.glyphs, isNotNull, reason: s);
      }
    });

    test('Roman numerals in text are their letters', () {
      final run = texts(lay(r'\text{Ⅳ}')).single;
      expect(run.glyphs, hasLength(2));
    });

    test('Cyrillic and IPA letters in math come from STIX Two', () {
      for (final s in ['Ж', 'ɔ', r'\openo']) {
        final g = lay(s).items.whereType<GlyphItem>().single;
        expect(identical(g.font, stix), isTrue, reason: s);
      }
    });
  });

  group('invisible characters (D4, D10, D15)', () {
    final xy = lay('xy').width;
    test('take no room and do not separate atoms', () {
      for (final c in [
        '\u2061', '\u2062', '\u2063', '\u2064', '\u200B', '\u200C', //
        '\u200D', '\u200E', '\u200F', '\u202A', '\u202E', '\u2066',
        '\u2069', '\u2028', '\u2029', '\u2060', '\uFEFF', '\u00AD',
        '\uFE0F', '\uFE0E',
      ]) {
        final l = lay('x${c}y');
        expect(l.width, closeTo(xy, close), reason: c.codeUnitAt(0).toString());
        expect(texts(l), isEmpty);
      }
    });

    test('invisible times between a number and a letter adds no space', () {
      expect(lay('2\u2062x').width, closeTo(lay('2x').width, close));
    });

    test('a variation selector does not swallow its base', () {
      final l = lay('a\uFE0Fb');
      expect(l.items.whereType<GlyphItem>(), hasLength(2));
      expect(l.width, closeTo(lay('ab').width, close));
    });

    test('an ideographic space is an em', () {
      expect(lay('x\u3000y').width, closeTo(xy + 1, close));
    });
  });

  group('drawn symbols (D5)', () {
    test('check marks, crosses and heavy arrows are paths', () {
      for (final c in ['✔', '✘', '✗', '✕', '✖', '❌', '✅', '❎', '❗', '➔', '⮕']) {
        final l = lay(c);
        expect(texts(l), isEmpty, reason: c);
        expect(l.items.whereType<PathItem>(), isNotEmpty, reason: c);
        expect(l.width, greaterThan(0.4), reason: c);
      }
    });

    test('with an emoji variation selector, too', () {
      final l = lay('\u2714\uFE0F');
      expect(texts(l), isEmpty);
      expect(l.items.single, isA<PathItem>());
    });

    test('every arrow of U+2B00\u20132BFF the fonts lack is drawn', () {
      const ranges = [
        (0x2B00, 0x2B03), (0x2B08, 0x2B0B), (0x2B0E, 0x2B11), //
        (0x2B4D, 0x2B4F), (0x2B5A, 0x2B73), (0x2B76, 0x2B94),
        (0x2B98, 0x2BB8), (0x2BEC, 0x2BEF),
      ];
      var count = 0;
      for (final (from, to) in ranges) {
        for (var cp = from; cp <= to; cp++, count++) {
          final c = String.fromCharCode(cp);
          final l = lay(c);
          expect(texts(l), isEmpty, reason: c);
          expect(l.items.whereType<PathItem>(), isNotEmpty, reason: c);
          expect(l.width, greaterThan(0.3), reason: c);
          expect(l.height + l.depth, greaterThan(0.2), reason: c);
        }
      }
      expect(count, 109);
    });

    test('arrows are centred on the axis and point their way', () {
      final axis = MathFont.latinModern.constant('axisHeight');
      // \u2B62 rightwards: wider than tall; \u2B63 downwards: taller than wide.
      final right = lay('\u2B62'), down = lay('\u2B63');
      expect(right.width, greaterThan(right.height + right.depth));
      expect(down.height + down.depth, greaterThan(down.width));
      for (final c in ['\u2B62', '\u2B63', '\u2B08', '\u2B94', '\u2BA8']) {
        // Paths are y down from the baseline.
        final ys = [
          for (final i in lay(c).items.whereType<PathItem>())
            for (final cmd in i.commands)
              if (cmd case MoveTo(:final y) || LineTo(:final y)) y,
        ];
        final mid = -(ys.reduce(math.min) + ys.reduce(math.max)) / 2;
        expect(mid, closeTo(axis, 0.01), reason: c);
      }
    });

    test('white arrows are outlines: a contour and a hole', () {
      for (final c in ['\u2B00', '\u2B88', '\u2BB8']) {
        final p = lay(c).items.whereType<PathItem>().single;
        expect(p.commands.whereType<MoveTo>().length, greaterThan(1));
      }
    });

    test('an arrow in text is drawn', () {
      final run = texts(lay('\\text{go \u2B62}')).single;
      expect(run.glyphs!.whereType<PathItem>(), hasLength(1));
    });
  });

  group('fallback-font large operators (D6)', () {
    test('STIX operators have a display size, centred on the axis', () {
      final axis = MathFont.latinModern.constant('axisHeight');
      for (final op in [r'\fint', r'\sqint', r'\intbar', r'\upint']) {
        final inline = lay(op), display = lay(op, display: true);
        expect(
          display.height + display.depth,
          greaterThan(1.8 * (inline.height + inline.depth)),
          reason: op,
        );
        expect(
          (display.height - display.depth) / 2,
          closeTo(axis, 1e-6),
          reason: op,
        );
      }
    });

    test('a large operator drawn with a small glyph is enlarged', () {
      final l = lay(r'\bigcurlyvee', display: true);
      expect(l.height + l.depth, closeTo(1.4, 1e-6));
    });
  });

  group('fallback-font and drawn delimiters stretch (D7)', () {
    const tall = r'\frac{a}{\frac{b}{\frac{c}{\frac{d}{e}}}}';
    for (final d in [
      (r'\lBrace', r'\rBrace'),
      (r'\llangle', r'\rrangle'),
      (r'\lmoustache', r'\rmoustache'),
      (r'\llfloor', r'\rrfloor'),
      (r'\Lbag', r'\Rbag'),
      (r'\lParen', r'\rParen'),
      (r'\bracevert', r'\bracevert'),
      ('⦃', '⦄'),
      ('⟦', '⟧'),
    ]) {
      test('${d.$1} grows with what it encloses', () {
        final body = lay(tall);
        final l = lay('\\left${d.$1} $tall \\right${d.$2}');
        // The left delimiter's items come first, before the body's.
        final first = l.items.first;
        final left = l.items
            .where((i) => i.info.span == first.info.span)
            .toList();
        final h = inkHeight(left.take(left.length ~/ 2).toList());
        expect(h, greaterThan(0.85 * (body.height + body.depth)));
      });
    }

    test('typed CJK and fullwidth brackets are delimiters', () {
      final r = parseLatex(r'\left〈 \frac{a}{b} \right〉 \left（ x \right）');
      expect(r.hasErrors, isFalse);
      expect(
        lay(r'\left〈 x \right〉').width,
        closeTo(lay(r'\left\langle x \right\rangle').width, close),
      );
    });
  });

  group('wide accents (D8, D9)', () {
    test(r'\widehat and \widetilde cover a long base', () {
      for (final a in [r'\widehat', r'\widetilde', r'\widecheck']) {
        final base = lay('abcdefghij').width;
        final l = lay('$a{abcdefghij}');
        final paths = l.items.whereType<PathItem>();
        expect(paths, isNotEmpty, reason: a);
        expect(l.width, closeTo(base, 1e-6), reason: a);
      }
    });

    test(r'\utilde stretches', () {
      double tilde(String s) {
        final l = lay(
          r'\utilde{'
          '$s}',
        );
        final g = l.items.last;
        return switch (g) {
          GlyphItem() => g.font.metrics(g.glyph).advance * g.size,
          PathItem() => l.width,
          _ => 0,
        };
      }

      expect(tilde('abc'), greaterThan(1.5 * tilde('a')));
    });
  });

  group('fullwidth and CJK punctuation (D11)', () {
    test('take the classes and glyphs of what they stand for', () {
      expect(lay('（a＋b）＝c，d').width, closeTo(lay('(a+b)=c,d').width, close));
      expect(texts(lay('〈x〉《y》「z」')), isEmpty);
    });
  });

  group('typed radicals (D12)', () {
    test('√, ∛ and ∜ take the next atom as their radicand', () {
      expect(lay('√2').width, closeTo(lay(r'\sqrt{2}').width, close));
      expect(lay('∛x').width, closeTo(lay(r'\sqrt[3]{x}').width, close));
      expect(lay('∜{x+1}').width, closeTo(lay(r'\sqrt[4]{x+1}').width, close));
      expect(lay('√x^2').width, closeTo(lay(r'\sqrt{x}^2').width, close));
      expect(lay('√2').items.whereType<RectItem>(), hasLength(1));
    });

    test(r'a lone √ and \surd stay the sign', () {
      expect(lay('√').items.whereType<RectItem>(), isEmpty);
      expect(lay(r'\surd x').items.whereType<RectItem>(), isEmpty);
      expect(lay('√ +').items.whereType<RectItem>(), isEmpty);
    });
  });

  group('number forms and letters standing for others (D13, D14, D15)', () {
    test('Arabic mathematical letters are their letters, as text', () {
      expect(texts(lay('\u{1EE00}')).single.text, '\u0627');
      expect(texts(lay('\u{1EE21}')).single.text, '\u0628\u200D');
      expect(texts(lay('\u{1EE42}')).single.text, '\u200D\u062C');
      expect(texts(lay('\u{1EE61}')).single.text, '\u0628\u0640');
    });

    test('Roman numerals are upright letters', () {
      expect(lay('Ⅳ').width, closeTo(lay(r'\mathrm{IV}').width, 0.05));
      expect(lay('ⅻ').width, closeTo(lay(r'\mathrm{xii}').width, 0.05));
    });

    test('number forms the fonts lack are built', () {
      for (final c in ['⅐', '⅑', '⅒', '↉', '↊', '↋', 'Ↄ', 'ↄ', 'ₔ']) {
        final l = lay(c);
        expect(texts(l), isEmpty, reason: c);
        expect(l.items, isNotEmpty, reason: c);
      }
    });

    test('enclosing marks are drawn round their character', () {
      for (final c in ['1\u20E3', 'x\u20E0', 'x\u20E2', 'x\u20DD']) {
        final l = lay(c);
        expect(texts(l), isEmpty, reason: c);
        expect(l.items.whereType<PathItem>(), hasLength(1), reason: c);
        expect(l.width, greaterThan(lay(c.substring(0, 1)).width));
      }
    });

    test('symbols the fonts lack in Misc Math Symbols-A are drawn', () {
      for (final c in ['⟊', '⟎', '⟏']) {
        expect(lay(c).items.single, isA<PathItem>(), reason: c);
      }
    });
  });

  group('fills outside tables (D16)', () {
    test('draw at a minimum width', () {
      final ab = lay('ab').width;
      expect(lay(r'a\dotfill b').width, greaterThan(ab + 1.5));
      expect(
        flat(lay(r'a\dotfill b')).whereType<GlyphItem>().length,
        greaterThan(3),
      );
      expect(lay(r'a\hrulefill b').items.whereType<RectItem>(), hasLength(1));
      expect(lay(r'\upbracefill').items, isNotEmpty);
      expect(lay(r'\downbracefill').items, isNotEmpty);
    });

    test('take no room of their own in a table cell', () {
      expect(
        lay(r'\begin{array}{c} a\dotfill b \end{array}').width,
        closeTo(lay(r'\begin{array}{c} ab \end{array}').width, close),
      );
    });
  });
}
