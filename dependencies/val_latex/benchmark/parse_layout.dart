// Parse and layout time over the coverage corpus, compiled to native code.
//
//   just bench            # print timings
//   just bench --budget   # also fail when a timing exceeds its budget (CI)
//   just bench-js         # the same, compiled to JavaScript, under Node
//
// Budgets are loose (tens of times the timings on a laptop) so shared CI
// machines pass; they catch accidental quadratic behaviour, not 10%
// regressions.
import '../test/corpus/corpus.dart';
import 'package:val_latex/val_latex.dart';

/// Microseconds.
const _budgets = {
  'parse': 200.0,
  'layout': 500.0,
  'streaming update': 2000.0,
  'long formula': 100000.0,
};

/// Compiled to JavaScript the budgets are five times looser.
const _platformFactor = identical(1, 1.0) ? 5.0 : 1.0;

void main(List<String> args) {
  final results = <String, double>{};
  final font = MathFont.latinModern;
  // Warm up (JIT/AOT caches, font tables).
  for (var i = 0; i < 3; i++) {
    for (final f in corpus) {
      layoutFormula(parseLatex(f), font: font);
    }
  }
  const rounds = 20;
  final parse = Stopwatch();
  final layout = Stopwatch();
  for (var r = 0; r < rounds; r++) {
    for (final f in corpus) {
      parse.start();
      final p = parseLatex(f);
      parse.stop();
      layout.start();
      layoutFormula(p, font: font);
      layout.stop();
    }
  }
  final n = rounds * corpus.length;
  final chars = corpus.fold<int>(0, (a, f) => a + f.length) * rounds;
  String us(Stopwatch s) => (s.elapsedMicroseconds / n).toStringAsFixed(1);
  print(
    '${corpus.length} formulas × $rounds rounds '
    '(average ${chars ~/ n} characters)',
  );
  print('parse:  ${us(parse)} µs per formula');
  print('layout: ${us(layout)} µs per formula');
  results['parse'] = parse.elapsedMicroseconds / n;
  results['layout'] = layout.elapsedMicroseconds / n;

  // Streaming: re-parse and lay out every prefix of a long formula, as a
  // widget would while an LLM streams it in.
  const long =
      r'\frac{1}{\Bigl(\sqrt{\phi \sqrt{5}}-\phi\Bigr) e^{\frac25 \pi}} = 1+\frac{e^{-2\pi}} {1+\frac{e^{-4\pi}} {1+\frac{e^{-6\pi}} {1+\frac{e^{-8\pi}} {1+\cdots} } } }';
  final s = Stopwatch()..start();
  for (var i = 1; i <= long.length; i++) {
    layoutFormula(parseLatex(long.substring(0, i)), font: font);
  }
  s.stop();
  print(
    'streaming ${long.length} prefixes of a ${long.length}-character '
    'formula: ${(s.elapsedMicroseconds / 1000).toStringAsFixed(1)} ms total, '
    '${(s.elapsedMicroseconds / long.length).toStringAsFixed(0)} µs per update',
  );
  results['streaming update'] = s.elapsedMicroseconds / long.length;

  // A long document-sized formula: 400 fractions, about 8000 characters.
  final big = [
    for (var i = 0; i < 400; i++)
      r'rac{a_{'
          '$i'
          r'}}{b^2} +',
  ].join(' ');
  final t = Stopwatch()..start();
  layoutFormula(parseLatex(big), font: font);
  t.stop();
  print(
    'one ${big.length}-character formula: '
    '${(t.elapsedMicroseconds / 1000).toStringAsFixed(1)} ms',
  );
  results['long formula'] = t.elapsedMicroseconds.toDouble();

  // Under Node the flag comes as -Dbudget=true at compile time.
  if (args.contains('--budget') || const bool.fromEnvironment('budget')) {
    final over = [
      for (final MapEntry(:key, :value) in results.entries)
        if (value > _budgets[key]! * _platformFactor)
          '$key: ${value.toStringAsFixed(0)} µs > budget '
              '${(_budgets[key]! * _platformFactor).toStringAsFixed(0)} µs',
    ];
    if (over.isNotEmpty) {
      // Thrown so the process fails on the VM and under Node alike.
      throw StateError('Over budget:\n  ${over.join('\n  ')}');
    } else {
      print('all within budget');
    }
  }
}
