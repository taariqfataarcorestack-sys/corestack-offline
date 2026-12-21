import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

import 'corpus/corpus.dart';

MathLayout lay(String s, {bool display = false}) =>
    renderLatex(s, layoutOptions: LayoutOptions(displayMode: display));

Iterable<GlyphItem> glyphs(MathLayout l) => l.items.whereType<GlyphItem>();

void main() {
  final font = MathFont.latinModern;
  final axis = font.constant('axisHeight');

  group('symbols', () {
    test('symbols no math font has are built from paths', () {
      for (final c in [r'\Finv', r'\Game', r'\circledS', r'\Earth']) {
        final l = lay(c);
        expect(l.items, isNotEmpty, reason: c);
        expect(l.items.every((i) => i is PathItem), isTrue, reason: c);
        expect(l.width, greaterThan(0.3), reason: c);
        expect(l.height, greaterThan(0.3), reason: c);
      }
    });

    test('letters are math italic, digits upright', () {
      final g = glyphs(lay('x1')).toList();
      expect(g[0].glyph, font.glyph(0x1D465));
      expect(g[1].glyph, font.glyph(0x31));
    });

    test('font commands pick math alphabets', () {
      expect(glyphs(lay(r'\mathbb{R}')).single.glyph, font.glyph(0x211D));
      expect(glyphs(lay(r'\mathbf{v}')).single.glyph, font.glyph(0x1D42F));
      expect(glyphs(lay(r'\mathrm{d}')).single.glyph, font.glyph(0x64));
      expect(glyphs(lay(r'\mathcal{L}')).single.glyph, font.glyph(0x2112));
    });

    test('TeX spacing: medium around +, thick around =, none after unary', () {
      final ab = lay('ab').width;
      final plus = lay('a+b').width;
      final unary = lay('+b').width;
      final rel = lay('a=b').width;
      final plusW = font.metrics(font.glyph(0x2B)).advance;
      final eqW = font.metrics(font.glyph(0x3D)).advance;
      expect(plus - ab - plusW, closeTo(8 / 18, 1e-6));
      expect(rel - ab - eqW, closeTo(10 / 18, 1e-6));
      expect(unary, lessThan(plus - lay('a').width));
    });

    test('no bin spacing in script style', () {
      final sup = lay('x^{a+b}').width - lay('x^{ab}').width;
      final plusW = font.metrics(font.glyph(0x2B)).advance * 0.7;
      expect(sup, closeTo(plusW, 1e-6));
    });
  });

  group('scripts', () {
    test('superscripts are raised and smaller', () {
      final l = lay('x^2');
      final two = glyphs(l).last;
      expect(two.size, closeTo(0.7, 1e-9));
      expect(two.y, lessThan(0));
    });

    test('subscripts are lowered', () {
      expect(glyphs(lay('x_2')).last.y, greaterThan(0));
    });

    test('display sums take limits above and below', () {
      final l = lay(r'\sum_{i=1}^n', display: true);
      // The limit is in script style: its script-size (ssty) glyph.
      final nGlyph = font.scriptVariant(font.glyph(0x1D45B), 1);
      final n = glyphs(l).firstWhere((g) => g.glyph == nGlyph);
      final sigma = glyphs(l).first;
      expect(n.y, lessThan(sigma.y - 0.5));
    });

    test('display operators are bigger than text ones', () {
      expect(
        lay(r'\sum', display: true).height,
        greaterThan(lay(r'\sum').height),
      );
    });
  });

  group('fractions and radicals', () {
    test('fraction bar sits on the axis', () {
      final bar = lay(r'\frac{a}{b}').items.whereType<RectItem>().single;
      expect(-(bar.y + bar.height / 2), closeTo(axis, 1e-9));
    });

    test('binomials have no bar but delimiters', () {
      final l = lay(r'\binom{n}{k}');
      expect(l.items.whereType<RectItem>(), isEmpty);
      expect(glyphs(l).length, 4);
    });

    test('display fractions are taller', () {
      expect(
        lay(r'\frac{a}{b}', display: true).height,
        greaterThan(lay(r'\frac{a}{b}').height),
      );
    });

    test('radical covers its body', () {
      final body = lay(r'\frac{a}{b}', display: true);
      final root = lay(r'\sqrt{\frac{a}{b}}', display: true);
      expect(root.height, greaterThan(body.height));
      expect(root.depth, greaterThanOrEqualTo(body.depth - 1e-9));
    });
  });

  group('delimiters', () {
    test(r'\left…\right grows with its content', () {
      final small = lay(r'\left( x \right)');
      final big = lay(r'\left( \frac{\frac{a}{b}}{c} \right)', display: true);
      expect(
        big.height + big.depth,
        greaterThan(small.height + small.depth + 1),
      );
    });

    test('sized delimiters grow by size', () {
      final h = [
        for (final c in [r'\big(', r'\Big(', r'\bigg(', r'\Bigg('])
          lay(c).height + lay(c).depth,
      ];
      expect(h, orderedEquals([...h]..sort()));
      expect(h.last, greaterThan(2.5));
    });
  });

  group('arrays', () {
    test('matrix cells are laid out in a grid', () {
      final l = lay(r'\begin{matrix} a & b \\ c & d \end{matrix}');
      final g = glyphs(l).toList();
      expect(g, hasLength(4));
      expect(g[0].y, closeTo(g[1].y, 1e-9));
      expect(g[2].y, greaterThan(g[0].y));
      expect(g[1].x, greaterThan(g[0].x));
    });

    test('arrays are centred on the axis', () {
      final l = lay(r'\begin{matrix} a \\ b \end{matrix}');
      expect((l.height - l.depth) / 2, closeTo(axis, 1e-9));
    });

    test('align numbers its rows', () {
      final l = lay(
        r'\begin{align} a &= b \\ c &= d \notag \\ e &= f \end{align}',
        display: true,
      );
      expect(l.equationNumbers, hasLength(2));
      expect(
        l.equationNumbers[1].baseline,
        greaterThan(l.equationNumbers[0].baseline),
      );
    });

    test('a formula \\tag becomes an equation number', () {
      expect(lay(r'x \tag{3}', display: true).equationNumbers, hasLength(1));
    });

    test('rules in arrays', () {
      final l = lay(r'\begin{array}{c|c} \hline a & b \end{array}');
      expect(l.items.whereType<RectItem>().length, 2);
    });

    test("a \\multicolumn's own rules replace the columns' at its edges", () {
      // Columns have no rules; the spanning cell asks for |c|.
      final l = lay(
        r'\begin{array}{cc} \multicolumn{2}{|c|}{wide} \\ a & b \end{array}',
      );
      final rules = l.items.whereType<RectItem>().toList();
      expect(rules, hasLength(2));
      final rowBottom = glyphs(l).firstWhere((g) => g.y > 0).y;
      for (final r in rules) {
        // Only beside the first row.
        expect(r.y + r.height, lessThan(rowBottom));
      }
      // Inner edge of a span not starting the row keeps the column's rule.
      final inner = lay(
        r'\begin{array}{c|cc} x & \multicolumn{2}{c}{wide} \end{array}',
      );
      expect(inner.items.whereType<RectItem>(), hasLength(1));
    });

    test('paragraph columns wrap their text to the column width', () {
      final narrow = lay(
        r'\begin{array}{p{4em}} one two three four five six \end{array}',
      );
      final words = narrow.items.whereType<TextItem>().toList();
      expect({for (final w in words) w.y}.length, greaterThan(1));
      for (final w in words) {
        expect(w.x + w.width, lessThanOrEqualTo(0.5 + 4 + 1e-9));
      }
      // p puts the first line on the row baseline, b the last.
      double firstY(String spec) => lay(
        '\\begin{array}{${spec}c} one two three four five six & x \\end{array}',
      ).items.whereType<TextItem>().first.y;
      double xY(String spec) => glyphs(
        lay(
          '\\begin{array}{${spec}c} one two three four five six & x \\end{array}',
        ),
      ).last.y;
      expect(firstY('p{4em}'), closeTo(xY('p{4em}'), 1e-9));
      expect(firstY('b{4em}'), lessThan(xY('b{4em}')));
    });

    test('column rules stop at a \\multicolumn spanning them', () {
      final l = lay(
        r'\begin{array}{c|c} \multicolumn{2}{c}{wide} \\ a & b \\ c & d \end{array}',
      );
      final rule = l.items.whereType<RectItem>().single;
      final wide = l.items.whereType<TextItem>().isNotEmpty
          ? l.items.whereType<TextItem>().first.y
          : glyphs(l).first.y;
      // The rule starts below the spanning row and runs to the bottom.
      expect(rule.y, greaterThan(wide));
      expect(rule.y + rule.height, closeTo(l.depth, 1e-9));
    });
  });

  group('text and colour', () {
    test('text runs are one item', () {
      final t = lay(r'\text{hello world}').items.whereType<TextItem>().single;
      expect(t.text, 'hello world');
      expect(t.glyphs, isNotNull);
    });

    test('text keeps script size inside scripts', () {
      final t = lay(r'x_{\text{max}}').items.whereType<TextItem>().single;
      expect(t.size, closeTo(0.7, 1e-9));
    });

    test('unshapeable text is left to the host text engine', () {
      final t = lay(r'\text{مرحبا}').items.whereType<TextItem>().single;
      expect(t.glyphs, isNull);
    });

    test('colour applies to every item inside', () {
      final l = lay(r'\color{red} \frac{a}{b}');
      expect(
        l.items.every((i) => i.color == const LatexColor(0xFFFF0000)),
        isTrue,
      );
    });

    test('items carry spans and node ids', () {
      const src = r'a+\alpha';
      final l = renderLatex(src);
      final alpha = glyphs(l).last;
      expect(alpha.info.span!.textOf(src), r'\alpha');
      expect(alpha.info.nodeId, isNotNull);
    });

    test('classes and links are attached', () {
      final l = renderLatex(
        r'\htmlClass{step}{x}\href{https://a.b}{y}',
        parseOptions: const ParseOptions(trust: true),
      );
      final g = glyphs(l).toList();
      expect(g[0].info.classes, ['step']);
      expect(g[1].info.link, 'https://a.b');
    });
  });

  group('robustness', () {
    test('incomplete input can show a placeholder', () {
      final l = renderLatex(
        r'\frac{a}{',
        layoutOptions: const LayoutOptions(
          incomplete: IncompleteStyle.placeholder,
        ),
      );
      expect(l.items.whereType<RectItem>().length, 2);
    });

    test('errors render in the error colour', () {
      final l = lay(r'\zzz');
      expect(l.items.single.color, const LatexColor(0xFFCC0000));
    });

    test('every corpus formula lays out in both styles', () {
      for (final f in corpus) {
        for (final display in [false, true]) {
          final l = lay(f, display: display);
          expect(
            l.width.isFinite && l.height.isFinite && l.depth.isFinite,
            isTrue,
            reason: f,
          );
        }
      }
    });

    test('every prefix of every corpus formula lays out', () {
      for (final f in corpus) {
        for (var i = 1; i < f.length; i += 3) {
          final c = f.codeUnitAt(i);
          if (c >= 0xDC00 && c <= 0xDFFF) continue;
          expect(
            () => lay(f.substring(0, i)),
            returnsNormally,
            reason: f.substring(0, i),
          );
        }
      }
    });
  });

  group('KaTeX width parity fixes', () {
    double w(String s) => renderLatex(s).width;

    test('ellipses are three dots with thin spaces', () {
      expect(w(r'\ldots'), closeTo(3 * 0.278 + 2 / 6, 0.01));
      expect(w(r'\cdots'), closeTo(w(r'\ldots'), 0.01));
      // No punctuation spacing in scripts.
      final script = renderLatex(r'x^{\cdots}').width - w('x');
      expect(script, lessThan(0.7 * 3 * 0.3 + 0.1));
    });

    test('braces fit their content', () {
      final content = w('a+b+c+d+e');
      expect(w(r'\overbrace{a+b+c+d+e}'), closeTo(content, 0.01));
    });

    test(r'\pmod has no operator space', () {
      // KaTeX 0.16.22 in Chrome: 4.546 em.
      expect(w(r'x \pmod a'), closeTo(4.546, 0.05));
      expect(toLatex(parseLatex(r'\pmod a')), isNot(contains('operatorname')));
    });

    test(r'\set turns the first bar into \mid', () {
      expect(toLatex(parseLatex(r'\set{x|x<5}')), contains(r'\mid'));
      expect(toLatex(parseLatex(r'\Set{x|x<5}')), contains(r'\middle|'));
      expect(
        RegExp(r'middle').allMatches(toLatex(parseLatex(r'\Braket{a|b|c}'))),
        hasLength(2),
      );
    });
  });

  test('textDirection sets the base direction of text runs', () {
    TextItem run(LayoutOptions o) => renderLatex(
      r'\text{abc}',
      layoutOptions: o,
    ).items.whereType<TextItem>().single;
    expect(run(const LayoutOptions()).rtl, isNull);
    expect(
      run(const LayoutOptions(textDirection: TextRunDirection.rtl)).rtl,
      isTrue,
    );
    expect(
      run(const LayoutOptions(mathDirection: MathDirection.rtl)).rtl,
      isNull,
    );
  });

  test('script styles use the font\'s script-size glyphs (ssty)', () {
    final x = font.glyph(0x1D465);
    expect(font.scriptVariant(x, 1), isNot(x));
    final l = lay('a^x');
    expect(glyphs(l).last.glyph, font.scriptVariant(x, 1));
    final ll = lay('a^{b^x}');
    expect(glyphs(ll).last.glyph, font.scriptVariant(x, 2));
  });

  test('recordBreakPoints lists where the formula could break', () {
    final l = renderLatex(
      'a+b=c',
      layoutOptions: const LayoutOptions(recordBreakPoints: true),
    );
    // After + and after = (the inline policy).
    expect(l.breakPoints, hasLength(2));
    expect(l.breakPoints.first, lessThan(l.breakPoints.last));
    expect(renderLatex('a+b=c').breakPoints, isEmpty);
  });
}
