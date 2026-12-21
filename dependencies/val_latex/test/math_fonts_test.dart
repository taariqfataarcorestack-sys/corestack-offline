// Reads font fixtures from disk.
@TestOn('vm')
library;

import 'dart:io';

import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

import 'corpus/corpus.dart';

/// The corpus laid out in math fonts other than Latin Modern and STIX
/// (subsets in test/fonts/math, see its README).
void main() {
  const trusted = ParseOptions(trust: true);
  for (final name in [
    'FiraMath.otf',
    'LibertinusMath.otf',
    'GaramondMath.otf',
    'NotoSansMath.ttf',
  ]) {
    group(name, () {
      final font = MathFont.fromBytes(
        File('test/fonts/math/$name').readAsBytesSync(),
      );

      test('its MATH constants are read', () {
        expect(font.constant('axisHeight'), inExclusiveRange(0.1, 0.4));
        expect(
          font.constant('fractionRuleThickness'),
          inExclusiveRange(0.01, 0.12),
        );
        expect(font.constant('displayOperatorMinHeight'), greaterThan(1));
      });

      test('every corpus formula lays out, in its glyphs', () {
        final problems = <String>[];
        for (final f in corpus) {
          for (final display in [false, true]) {
            final l = renderLatex(
              f,
              font: font,
              parseOptions: trusted,
              layoutOptions: LayoutOptions(displayMode: display),
            );
            final reference = renderLatex(
              f,
              parseOptions: trusted,
              layoutOptions: LayoutOptions(displayMode: display),
            );
            if (!l.width.isFinite || !l.height.isFinite) {
              problems.add('$f: not finite');
            }
            // The same formula in another design is about as wide
            // (Libertinus's triangles are about half Latin Modern's).
            if (reference.width > 0.5 &&
                (l.width < 0.55 * reference.width ||
                    l.width > 1.6 * reference.width)) {
              problems.add(
                '$f: ${l.width.toStringAsFixed(2)} em against '
                '${reference.width.toStringAsFixed(2)}',
              );
            }
          }
        }
        expect(problems, isEmpty);
        // Letters and operators come from the font itself.
        final l = renderLatex(r'x + y = \int_0^1 f', font: font);
        final glyphs = l.items.whereType<GlyphItem>();
        expect(glyphs.every((g) => identical(g.font, font)), isTrue);
      });

      test('structures keep their shape', () {
        double top(MathLayout l, String tex) => l.items
            .whereType<GlyphItem>()
            .map((g) => g.y)
            .reduce((a, b) => a < b ? a : b);
        // A fraction: numerator above the baseline, denominator below.
        final frac = renderLatex(r'\frac{a}{b}', font: font);
        final ys = frac.items.whereType<GlyphItem>().map((g) => g.y).toList()
          ..sort();
        expect(ys.first, lessThan(0));
        expect(ys.last, greaterThan(0));
        // A big operator is bigger in display style.
        final text = renderLatex(r'\sum', font: font);
        final display = renderLatex(
          r'\sum',
          font: font,
          layoutOptions: const LayoutOptions(displayMode: true),
        );
        expect(
          display.height + display.depth,
          greaterThan(text.height + text.depth),
        );
        // Delimiters grow around tall content, without gaps.
        final tall = renderLatex(
          r'\left( \frac{\frac{a}{b}}{\frac{c}{d}} \right)',
          font: font,
        );
        final paren = renderLatex(r'\left( x \right)', font: font);
        expect(
          tall.height + tall.depth,
          greaterThan(paren.height + paren.depth + 0.5),
        );
        expect(top(tall, ''), lessThan(top(paren, '')));
        // A root covers its radicand.
        final root = renderLatex(r'\sqrt{x^2+1}', font: font);
        expect(root.width, greaterThan(renderLatex('x^2+1', font: font).width));
      });
    });
  }

  test('a CFF FontMatrix scales and shears the outlines', () {
    // The same subset with FontMatrix [0.0005 0 0.0001 0.0005 0 0] at
    // 1000 units per em (made with fontTools): x' = x/2 + y/10, y' = y/2.
    final plain = MathFont.symbols(
      File('test/fonts/math/FiraMath-Plain.otf').readAsBytesSync(),
    );
    final skewed = MathFont.symbols(
      File('test/fonts/math/FiraMath-FontMatrix.otf').readAsBytesSync(),
    );
    final g = plain.glyph(0x48);
    expect(skewed.glyph(0x48), g);
    List<(double, double)> points(MathFont f) => [
      for (final c in f.outline(g).commands)
        if (c case MoveTo(:final x, :final y) || LineTo(:final x, :final y))
          (x, y),
    ];
    final a = points(plain), b = points(skewed);
    expect(b, hasLength(a.length));
    for (var i = 0; i < a.length; i++) {
      expect(b[i].$1, closeTo(a[i].$1 / 2 + a[i].$2 / 10, 1e-6));
      expect(b[i].$2, closeTo(a[i].$2 / 2, 1e-6));
    }
  });
}
