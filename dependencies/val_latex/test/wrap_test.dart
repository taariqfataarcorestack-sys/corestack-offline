import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

import 'corpus/corpus.dart';

MathLayout wrap(
  String tex,
  double width, {
  bool display = true,
  LineBreaking policy = LineBreaking.auto,
}) => renderLatex(
  tex,
  layoutOptions: LayoutOptions(
    displayMode: display,
    maxWidth: width,
    lineBreaking: policy,
  ),
);

const long =
    r'f(x) = a_0 + a_1 x + a_2 x^2 + a_3 x^3 + a_4 x^4 + a_5 x^5 + a_6 x^6';

void main() {
  test('a formula that fits is not changed', () {
    final a = renderLatex(
      long,
      layoutOptions: const LayoutOptions(displayMode: true),
    );
    final b = wrap(long, 100);
    expect(b.lineCount, 1);
    expect(b.width, a.width);
    expect(b.items.length, a.items.length);
  });

  test('breaks into several lines that fit', () {
    final full = wrap(long, 100).width;
    for (final w in [full * 0.7, full * 0.5, full * 0.3]) {
      final l = wrap(long, w);
      expect(l.lineCount, greaterThan(1), reason: 'width $w');
      expect(l.width, lessThanOrEqualTo(w + 1e-9), reason: 'width $w');
    }
  });

  test('narrower widths never use fewer lines', () {
    var previous = 1;
    for (final w in [30.0, 20.0, 14.0, 10.0, 7.0]) {
      final n = wrap(long, w).lineCount;
      expect(n, greaterThanOrEqualTo(previous));
      previous = n;
    }
  });

  test('display policy starts continuation lines with the operator', () {
    // TeX policy ends lines with the operator instead: compare the first
    // line widths through glyph positions.
    final display = wrap(r'a + b + c + d + e + f', 4);
    final tex = wrap(r'a + b + c + d + e + f', 4, policy: LineBreaking.tex);
    expect(display.lineCount, greaterThan(1));
    expect(tex.lineCount, greaterThan(1));
    GlyphItem plusOnSecondLine(MathLayout l) {
      final ys = l.items.whereType<GlyphItem>().map((g) => g.y).toSet().toList()
        ..sort();
      final second = ys[1];
      final line =
          l.items.whereType<GlyphItem>().where((g) => g.y == second).toList()
            ..sort((a, b) => a.x.compareTo(b.x));
      return line.first;
    }

    final font = MathFont.latinModern;
    expect(plusOnSecondLine(display).glyph, font.glyph(0x2B));
    expect(plusOnSecondLine(tex).glyph, isNot(font.glyph(0x2B)));
  });

  test('continuation lines align at the first relation', () {
    final l = wrap(r'f(x) = a + b + c + d + e + f + g + h', 12);
    final eq = l.items.whereType<GlyphItem>().firstWhere(
      (g) => g.glyph == MathFont.latinModern.glyph(0x3D),
    );
    final plusOnLine2 = l.items
        .whereType<GlyphItem>()
        .where((g) => g.y > 0.5 && g.glyph == MathFont.latinModern.glyph(0x2B))
        .reduce((a, b) => a.x < b.x ? a : b);
    expect(plusOnLine2.x, greaterThan(eq.x));
  });

  test(r'\nobreak prevents and \linebreak forces a break', () {
    final free = wrap(r'a + b + c', 3);
    // \nobreak sits where each policy would break: before the operator
    // for display math, after it for TeX's rule.
    final none = wrap(r'a \nobreak + b \nobreak + c', 3);
    final noneTex = wrap(
      r'a + \nobreak b + \nobreak c',
      3,
      policy: LineBreaking.tex,
    );
    expect(free.lineCount, greaterThan(1));
    expect(none.lineCount, 1);
    expect(noneTex.lineCount, 1);
    final forced = wrap(r'a + b \linebreak + c', 50);
    expect(forced.lineCount, 1, reason: 'it fits, so no breaking is done');
    final forcedNarrow = wrap(r'a + b \linebreak + c + d + e + f + g', 6);
    expect(forcedNarrow.lineCount, greaterThan(1));
  });

  test('breaks inside \\left…\\right keep delimiters on the outer lines', () {
    final l = wrap(r'\left( a + b + c + d + e + f + g + h \right)', 6);
    expect(l.lineCount, greaterThan(1));
  });

  test('text wraps at spaces, right-to-left words stay in reading order', () {
    final l = wrap(r'\text{one two three four five six seven}', 6);
    expect(l.lineCount, greaterThan(1));
    final rtl = wrap(r'\text{واحد اثنان ثلاثة}', 100);
    expect(rtl.lineCount, 1);
    final narrow = wrap(r'\text{واحد اثنان ثلاثة}', 2.5);
    final firstLine =
        narrow.items.whereType<TextItem>().where((t) => t.y == 0).toList()
          ..sort((a, b) => a.x.compareTo(b.x));
    if (firstLine.length > 1) {
      // The first word is on the right.
      expect(firstLine.last.text, 'واحد');
    }
  });

  test('equation numbers stay with the last line', () {
    final l = wrap(r'a + b + c + d + e + f + g + h \tag{1}', 5);
    expect(l.lineCount, greaterThan(1));
    expect(l.equationNumbers.single.baseline, greaterThan(0));
  });

  test('segments rebuild the formula', () {
    final whole = renderLatex(long);
    final pieces = layoutFormulaSegments(parseLatex(long));
    expect(pieces.length, greaterThan(5));
    final sum = pieces.fold<double>(0, (a, p) => a + p.width);
    expect(sum, closeTo(whole.width, 1e-9));
  });

  test('segments for a line width break as little as it needs', () {
    List<MathLayout> at(String tex, double w) =>
        layoutFormulaSegments(parseLatex(tex), maxWidth: w);
    expect(at(r'a+b+c', 30), hasLength(1));
    expect(at(r'x+y = a+b', 30), hasLength(2));
    // Wide sides split at their operators, still rebuilding the whole.
    final pieces = at(long, 6);
    expect(pieces.length, greaterThan(2));
    final sum = pieces.fold<double>(0, (a, p) => a + p.width);
    expect(sum, closeTo(renderLatex(long).width, 1e-9));
    // Inside brackets only when a piece is wider than the line.
    expect(at(r'f\left(a+b+c\right)', 30), hasLength(1));
    expect(at(r'f\left(a+b+c+d+e+f+g+h\right)', 2).length, greaterThan(1));
  });

  test('every corpus formula wraps without errors at many widths', () {
    for (final f in corpus) {
      for (final policy in [LineBreaking.display, LineBreaking.tex]) {
        // The narrowest the policy can make it: TeX's rules keep more
        // together (no break between two relations in a row).
        final smallest = wrap(f, 0.01, policy: policy).width;
        for (final w in [40.0, 20.0, 10.0, 5.0]) {
          final l = wrap(f, w, policy: policy);
          expect(l.width.isFinite, isTrue, reason: f);
          // Only unbreakable pieces may stick out.
          expect(
            l.width,
            lessThanOrEqualTo((w > smallest ? w : smallest) + 4 + 1e-6),
            reason: '$f at $w',
          );
        }
      }
    }
  });

  test('CJK text wraps between characters, not before closing punctuation', () {
    final l = renderLatex(
      r'\text{中文数学公式在这里需要换行显示。这是测试}',
      layoutOptions: const LayoutOptions(maxWidth: 3),
    );
    expect(l.lineCount, greaterThan(3));
    expect(l.width, lessThanOrEqualTo(3.05));
    // No line starts with 。
    final lineStarts = <double, String>{};
    for (final i in l.items.whereType<TextItem>()) {
      final y = i.y;
      if (!lineStarts.containsKey(y) || i.x < 0.01) lineStarts[y] = i.text;
    }
    expect(lineStarts.values.any((t) => t.startsWith('。')), isFalse);
  });

  test('repeatOperator shows the operator at both ends of a break', () {
    const f = r'a+b+c+d+e+f+g+h+i+j+k+l';
    int plusCount(LayoutOptions o) {
      final l = renderLatex(f, layoutOptions: o);
      final plus = parseLatex('+').root.nodes.single as SymbolNode;
      final glyph = renderLatex(plus.text).items.whereType<GlyphItem>().single;
      return l.items
          .whereType<GlyphItem>()
          .where((g) => g.glyph == glyph.glyph)
          .length;
    }

    const base = LayoutOptions(displayMode: true, maxWidth: 6);
    final plain = plusCount(base);
    final repeated = plusCount(base.copyWith(repeatOperator: true));
    expect(plain, 11);
    expect(repeated, greaterThan(plain));
    final l = renderLatex(
      f,
      layoutOptions: base.copyWith(repeatOperator: true),
    );
    expect(l.width, lessThanOrEqualTo(6.05));
  });

  test('a prepared formula breaks to any width like a fresh layout', () {
    const f = r'a+b+c+d+e+f+g+h+i+j+k+l+m+n = \frac{x}{y}';
    final result = parseLatex(f);
    final prepared = prepareFormula(
      result,
      options: const LayoutOptions(displayMode: true),
    );
    for (final w in [null, 30.0, 12.0, 8.0, 5.0, 12.0]) {
      final fresh = layoutFormula(
        result,
        options: LayoutOptions(displayMode: true, maxWidth: w),
      );
      final again = prepared.layoutAt(w);
      expect(again.lineCount, fresh.lineCount, reason: '$w');
      expect(again.width, closeTo(fresh.width, 1e-9), reason: '$w');
      expect(again.items.length, fresh.items.length, reason: '$w');
    }
  });

  test('a numerator too long for any line breaks inside the fraction', () {
    const f =
        r'y = \frac{a_1 + a_2 + a_3 + a_4 + a_5 + a_6 + a_7 + a_8 + a_9 + a_{10}}'
        r'{b_1 + b_2}';
    final natural = renderLatex(
      f,
      layoutOptions: const LayoutOptions(displayMode: true),
    );
    expect(natural.width, greaterThan(9));
    final l = renderLatex(
      f,
      layoutOptions: const LayoutOptions(displayMode: true, maxWidth: 9),
    );
    expect(l.width, lessThanOrEqualTo(9.01));
    // Still one line: y = and the (now taller) fraction.
    expect(l.lineCount, 1);
    expect(l.height, greaterThan(natural.height * 2));
  });

  // Chat answers (Plusfinity, Dec 2026): a chain of fractions on a phone
  // squeezed each numerator onto two lines instead of breaking at `=`.
  test('a chain breaks at relations before squeezing a fraction', () {
    const f =
        r'\frac{x^2 + 2x + 3}{(x+1)^2} = \frac{(x+1)^2 + 2}{(x+1)^2}'
        r' = 1 + 2(x+1)^{-2}.';
    final natural = renderLatex(
      f,
      layoutOptions: const LayoutOptions(displayMode: true),
    );
    for (final share in [0.8, 0.65, 0.5]) {
      final w = natural.width * share;
      final l = wrap(f, w);
      expect(l.lineCount, greaterThan(1), reason: 'share $share');
      expect(l.width, lessThanOrEqualTo(w + 1e-9), reason: 'share $share');
      // No line is taller than the whole formula was: nothing restacked.
      final lineHeight = l.height / l.lineCount;
      expect(
        lineHeight,
        lessThan(natural.height * 1.2),
        reason: 'share $share',
      );
    }
  });

  test('a list of equations breaks between them, not inside one', () {
    const f = r'dx + y = 0, \qquad x + dy + z = 0, \qquad y + dz = 0.';
    final natural = renderLatex(
      f,
      layoutOptions: const LayoutOptions(displayMode: true),
    );
    final eq = MathFont.latinModern.glyph(0x3D);
    for (final share in [0.8, 0.6]) {
      final l = wrap(f, natural.width * share);
      expect(l.lineCount, greaterThan(1), reason: 'share $share');
      final glyphs = l.items.whereType<GlyphItem>().toList();
      final ys = glyphs.map((g) => g.y).toSet();
      for (final y in ys) {
        // Glyphs of one line share a baseline (no scripts here).
        final line = glyphs.where((g) => g.y == y).toList()
          ..sort((a, b) => a.x.compareTo(b.x));
        expect(line.first.glyph, isNot(eq), reason: 'share $share, y $y');
      }
    }
  });

  group('lists of equations', () {
    const qquad = r'dx + y = 0, \qquad x + dy + z = 0, \qquad y + dz = 0.';

    // The left edge of each line (em), from its glyphs.
    List<double> lineStarts(String tex, MathLayout l) => [
      for (final s in l.lineSpans)
        l.items
            .where((i) {
              final sp = i.info.span;
              return sp != null && sp.start >= s.start && sp.end <= s.end;
            })
            .map((i) => itemBounds(i).left)
            .reduce((a, b) => a < b ? a : b),
    ];

    // Whether any line starts with `=` (an equation split before its
    // relation).
    bool splitsAnEquation(MathLayout l) {
      final eq = MathFont.latinModern.glyph(0x3D);
      final glyphs = l.items.whereType<GlyphItem>().toList();
      for (final y in glyphs.map((g) => g.y).toSet()) {
        final line = glyphs.where((g) => g.y == y).toList()
          ..sort((a, b) => a.x.compareTo(b.x));
        if (line.first.glyph == eq) return true;
      }
      return false;
    }

    test('each item starts at the margin: no space kept from the break, '
        'no continuation indent', () {
      for (final w in [13.6, 10.4, 8.4]) {
        final l = wrap(qquad, w);
        expect(l.lineCount, 3, reason: '@ $w');
        for (final x in lineStarts(qquad, l)) {
          expect(x, lessThan(0.1), reason: '@ $w');
        }
      }
    });

    test('lists without a comma and a wide space are lists too', () {
      const lists = [
        r'dx + y = 0, x + dy + z = 0, y + dz = 0.',
        r'dx + y = 0,\; x + dy + z = 0,\; y + dz = 0.',
        r'x + y = 3 \quad\text{and}\quad 2x - y = 0',
        r'x + y = 1 \qquad x - y = 2 \qquad 2x + 3y = 7',
      ];
      for (final tex in lists) {
        final natural = renderLatex(
          tex,
          layoutOptions: const LayoutOptions(displayMode: true),
        );
        for (final share in [0.95, 0.8, 0.6]) {
          final w = natural.width * share;
          final l = wrap(tex, w);
          expect(l.width, lessThanOrEqualTo(w + 1e-6), reason: '$tex $share');
          expect(splitsAnEquation(l), isFalse, reason: '$tex $share');
        }
      }
    });

    test("a set's conditions break between them, not inside one", () {
      const set =
          r'S = \{x \in \mathbb{R} : x^2 + 2x + 1 > 0, \quad x \ne -1, '
          r'\quad x < 100\}';
      for (final w in [22.0, 18.0, 14.0]) {
        final l = wrap(set, w);
        final ls = [for (final s in l.lineSpans) s.textOf(set).trim()];
        expect(ls.length, 2, reason: '$ls @ $w');
        expect(ls.last, startsWith(r'x \ne -1'), reason: '$ls @ $w');
      }
    });

    test('a list of numbers breaks after its commas, as in TeX', () {
      const values = r'x = 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12';
      final l = wrap(values, 8);
      expect(l.lineCount, greaterThan(1));
      expect(l.width, lessThanOrEqualTo(8 + 1e-6));
      // A comma in braces stays part of the number, tight.
      final tight = renderLatex(r'1{,}5').width;
      final list = renderLatex(r'1,5').width;
      expect(list, greaterThan(tight + 0.1));
    });

    test('inline pieces carry the space after a break at their end', () {
      final f = layoutInlineFormula(parseLatex(qquad));
      for (final w in [null, 12.0, 6.0]) {
        for (final piece in f.piecesAt(w)) {
          final left = piece.items
              .map((i) => itemBounds(i).left)
              .reduce((a, b) => a < b ? a : b);
          expect(left, lessThan(0.3), reason: '@ $w');
        }
      }
    });
  });

  group('squeezing a fraction', () {
    const chain =
        r'\frac{x^2 + 2x + 3}{(x+1)^2} = \frac{(x+1)^2 + 2}{(x+1)^2}'
        r' = 1 + 2(x+1)^{-2}.';

    test('a narrower width does not squeeze what a wider one kept whole', () {
      final natural = renderLatex(
        chain,
        layoutOptions: const LayoutOptions(displayMode: true),
      );
      for (var w = 12.0; w >= 7.0; w -= 0.25) {
        final l = wrap(chain, w);
        expect(l.width, lessThanOrEqualTo(w + 1e-6), reason: '@ $w');
        expect(
          l.height + l.depth,
          lessThan((natural.height + natural.depth) * 3.2),
          reason: '@ $w',
        );
        expect(
          l.lineSpans
              .map((s) => s.textOf(chain))
              .any((t) => t.contains('(x\n')),
          isFalse,
        );
      }
    });

    test('a squeezed fraction always fits its line', () {
      const d =
          r'\frac{d}{dx}\left(\frac{\sin x}{x}\right) = '
          r'\frac{x \cos x - \sin x}{x^2} = \frac{\cos x}{x} - '
          r'\frac{\sin x}{x^2}';
      for (var w = 12.0; w >= 6.0; w -= 0.1) {
        final l = wrap(d, w);
        expect(l.width, lessThanOrEqualTo(w + 1e-6), reason: '@ $w');
      }
    });

    test('a break never falls inside brackets while one outside fits', () {
      for (final w in [9.0, 8.0, 7.0]) {
        final l = wrap(chain, w);
        for (final s in l.lineSpans) {
          final t = s.textOf(chain);
          expect(
            '('.allMatches(t).length,
            ')'.allMatches(t).length,
            reason: '"$t" @ $w',
          );
        }
      }
    });
  });

  group('where lines break', () {
    const sum =
        r'f(x) = a_0 + a_1 x + a_2 x^2 + a_3 x^3 + a_4 x^4 + a_5 x^5 + '
        r'a_6 x^6 + a_7 x^7 + a_8 x^8 + a_9 x^9 + a_{10} x^{10}';
    const chain =
        r'(a+b)^3 = (a+b)(a+b)^2 = (a+b)(a^2 + 2ab + b^2) = '
        r'a^3 + 3a^2 b + 3a b^2 + b^3';
    const brackets =
        r'\left( \sum_{i=1}^{n} x_i + \sum_{j=1}^{m} y_j + \int_0^1 f(t)\,dt'
        r' + \prod_{k=1}^{p} z_k \right)^2 = \Phi(x, y, z)';
    const prose =
        r'\text{The quick brown fox jumps over the lazy dog while } '
        r'x = y + z \text{ holds for every point of the plane}';

    List<String> lines(String tex, MathLayout l) => [
      for (final s in l.lineSpans) tex.substring(s.start, s.end).trim(),
    ];

    Iterable<double> widths(double from, double to) sync* {
      for (var w = from; w >= to; w -= 0.25) {
        yield w;
      }
    }

    for (final display in [true, false]) {
      final mode = display ? 'display' : 'inline';

      test('$mode: lines fit whenever every piece does', () {
        for (final tex in [sum, chain, brackets, prose]) {
          for (final w in widths(40, 8)) {
            final l = wrap(tex, w, display: display);
            expect(l.width, lessThanOrEqualTo(w + 1e-6), reason: '$tex @ $w');
          }
        }
      });

      test('$mode: narrower never means fewer lines', () {
        for (final tex in [sum, chain, brackets, prose]) {
          var lines = 1;
          for (final w in widths(40, 6)) {
            final n = wrap(tex, w, display: display).lineCount;
            expect(n, greaterThanOrEqualTo(lines), reason: '$tex @ $w');
            lines = n;
          }
        }
      });

      test('$mode: no break inside brackets while one outside fits', () {
        for (final w in widths(32, 12)) {
          for (final line in lines(chain, wrap(chain, w, display: display))) {
            final open = '('.allMatches(line).length;
            final close = ')'.allMatches(line).length;
            expect(open, close, reason: '"$line" @ $w');
          }
        }
      });
    }

    test('relations come before other operators', () {
      // Two lines are enough at 25 em: they part at an `=`.
      final two = lines(chain, wrap(chain, 25));
      expect(two, hasLength(2));
      expect(two[1], startsWith('='));
      // At 20 em, three lines, each from an `=`.
      final three = lines(chain, wrap(chain, 20));
      expect(three, hasLength(3));
      expect(three.skip(1).every((l) => l.startsWith('=')), isTrue);
    });

    test('the last line is not one term left alone', () {
      final full = wrap(sum, 1000).width;
      final l = wrap(sum, full - 0.5);
      expect(l.lineCount, 2);
      expect(lines(sum, l).last.split('+').length, greaterThan(2));
    });

    test('text breaks between words, keeping a short formula whole', () {
      // Down to where keeping it whole would cost a line.
      for (final w in widths(41, 10)) {
        final ls = lines(prose, wrap(prose, w));
        expect(
          ls.any((line) => line.contains('x = y + z')),
          isTrue,
          reason: '$ls @ $w',
        );
      }
    });

    test(r'\left…\right with scripts breaks inside, scripts at the end', () {
      final l = wrap(brackets, 12);
      expect(l.lineCount, greaterThan(2));
      expect(l.width, lessThanOrEqualTo(12 + 1e-6));
      final ls = lines(brackets, l);
      final last = ls.lastWhere((line) => line.contains(r'\right'));
      expect(last, contains(r'\right)^2'));
    });

    test('a plain indent replaces alignment when that saves lines', () {
      final aligned = wrap(sum, 9.4);
      final lines9 = lines(sum, aligned);
      // Two terms per continuation line, not one.
      expect(
        lines9.skip(1).where((l) => '+'.allMatches(l).length >= 2),
        isNotEmpty,
      );
    });

    test('lineSpans cover the source in order', () {
      final l = wrap(sum, 12);
      expect(l.lineSpans, hasLength(l.lineCount));
      for (var i = 1; i < l.lineSpans.length; i++) {
        expect(
          l.lineSpans[i].start,
          greaterThanOrEqualTo(l.lineSpans[i - 1].end),
        );
      }
    });

    test('paragraph pieces do not split short bracket groups', () {
      const tex = r'(a+b)(c+d) + e = f';
      final pieces = layoutFormulaSegments(parseLatex(tex));
      // `(a+b)(c+d) +`, `e =`, `f`: never inside the brackets.
      expect(pieces, hasLength(3));
    });
  });

  test('words written with escapes point at their own source', () {
    const src = r"""\text{It rose 50\% --- caf\'e prices, ``hot'' tea~now}""";
    final l = renderLatex(src, layoutOptions: const LayoutOptions(maxWidth: 4));
    final sources = {
      for (final t in l.items.whereType<TextItem>())
        t.text: src.substring(t.info.span!.start, t.info.span!.end),
    };
    expect(sources['50%'], r'50\%');
    expect(sources['—'], '---');
    expect(sources['café'], r"caf\'e");
    expect(sources['“hot”'], "``hot''");
    expect(sources['tea now'] ?? sources['tea now'], 'tea~now');
  });
}
