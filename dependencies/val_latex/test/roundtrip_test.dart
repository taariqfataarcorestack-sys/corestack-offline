import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

import 'corpus/corpus.dart';

/// A layout reduced to what is painted, for comparing two formulas.
List<String> painted(MathLayout l) => [
  for (final i in l.items)
    switch (i) {
      GlyphItem() =>
        'g${i.glyph}@${i.x.toStringAsFixed(4)},${i.y.toStringAsFixed(4)}'
            '*${i.size.toStringAsFixed(3)}${i.color}',
      RectItem() =>
        'r${i.x.toStringAsFixed(4)},${i.y.toStringAsFixed(4)},'
            '${i.width.toStringAsFixed(4)},${i.height.toStringAsFixed(4)}${i.color}',
      LineItem() => 'l${i.x1.toStringAsFixed(4)},${i.y1.toStringAsFixed(4)}',
      PathItem() => 'p${i.commands.length}',
      TextItem() =>
        't${i.text}@${i.x.toStringAsFixed(4)},${i.y.toStringAsFixed(4)}',
      ImageItem() => 'i${i.source}',
      FillItem() => 'f${i.commands.length}',
      CompositeItem() => 'c${i.mode.name}',
    },
];

const trusted = ParseOptions(trust: true);

void main() {
  test('every corpus formula survives LaTeX → AST → LaTeX', () {
    final failures = <String>[];
    for (final f in corpus) {
      for (final display in [false, true]) {
        final opts = LayoutOptions(displayMode: display);
        final original = parseLatex(f, options: trusted);
        final encoded = toLatex(original);
        final again = parseLatex(encoded, options: trusted);
        if (again.hasErrors) {
          failures.add('ERRORS $f\n  → $encoded\n  ${again.errors.first}');
          continue;
        }
        final a = painted(layoutFormula(original, options: opts));
        final b = painted(layoutFormula(again, options: opts));
        if (a.join('|') != b.join('|')) {
          failures.add('DIFFERS ($display) $f\n  → $encoded');
        }
      }
    }
    expect(failures, isEmpty, reason: failures.take(15).join('\n'));
  });

  test('encoding reaches a fixed point after one normalisation', () {
    for (final f in corpus) {
      final once = toLatex(parseLatex(f, options: trusted));
      final twice = toLatex(parseLatex(once, options: trusted));
      final thrice = toLatex(parseLatex(twice, options: trusted));
      expect(thrice, twice, reason: f);
    }
  });

  test('examples', () {
    String enc(String s) => toLatex(parseLatex(s));
    expect(enc(r'\frac12'), r'\frac{1}{2}');
    expect(enc('x²'), r'x^{2}');
    expect(enc(r'a-b*c'), 'a-b*c');
    expect(enc(r'\not='), r'\not=');
    expect(enc(r'\text{50\% off}'), r'\text{50\% off}');
    expect(enc(r'x \tag{1}'), r'x\tag{1}');
  });

  test('ascii mode writes commands and keeps the layout', () {
    expect(toLatex(parseLatex('α ≤ ∑ x'), ascii: true), r'\alpha\le\sum x');
    final failures = <String>[];
    for (final f in corpus) {
      final original = parseLatex(f, options: trusted);
      final encoded = toLatex(original, ascii: true);
      final again = parseLatex(encoded, options: trusted);
      if (again.hasErrors ||
          painted(layoutFormula(original)).join('|') !=
              painted(layoutFormula(again)).join('|')) {
        failures.add('$f\n  → $encoded');
      }
    }
    expect(failures, isEmpty, reason: failures.take(10).join('\n'));
  });

  test('toLatex takes linear time', () {
    double millis(int n) {
      final result = parseLatex(r'x + \alpha ' * n);
      var best = double.infinity;
      for (var i = 0; i < 3; i++) {
        final watch = Stopwatch()..start();
        toLatex(result);
        final ms = watch.elapsedMicroseconds / 1000;
        if (ms < best) best = ms;
      }
      return best;
    }

    final small = millis(1000);
    final large = millis(4000);
    // Linear time grows 4 times from 1,000 to 4,000 terms; quadratic, 16.
    expect(
      large < 50 || large < small * 8,
      isTrue,
      reason: '$small → $large ms',
    );
  });
}
