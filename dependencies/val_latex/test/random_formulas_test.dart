import 'dart:math';

import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

/// Nested formulas from catalog pieces, with fixed seeds: nothing may
/// crash parsing, layout (also broken to a narrow width), speech, toLatex
/// or any prefix of the formula while it streams in.
void main() {
  final catalog = LatexCatalog.instance;
  const structural = {
    r'\end', r'\right', r'\middle', r'\endgroup', r'\verb', r'\cr', //
    r'\tabularnewline', r'\item', r'\\',
  };
  final commands =
      catalog.allCommands.where((c) => !structural.contains(c)).toList()
        ..sort();
  final environments = catalog.environments.toList()..sort();
  const atoms = ['x', 'a+b', '1', r'\alpha', '=', '(', ')', ',', '2'];

  String formula(Random rnd, int depth) {
    String sub() => formula(rnd, depth - 1);
    if (depth <= 0) return atoms[rnd.nextInt(atoms.length)];
    final cmd = commands[rnd.nextInt(commands.length)];
    return switch (rnd.nextInt(9)) {
      0 => '$cmd{${sub()}}{${sub()}}',
      1 => '$cmd{${sub()}}',
      2 => '${sub()}^{${sub()}}_{${sub()}}',
      3 => () {
        final env = environments[rnd.nextInt(environments.length)];
        final arg = rnd.nextBool() ? '{lc}' : (rnd.nextBool() ? '{2}' : '');
        return '\\begin{$env}$arg ${sub()} & ${sub()} \\\\ ${sub()} '
            '\\end{$env}';
      }(),
      4 => '\\left(${sub()}\\right)',
      5 => '\\frac{${sub()}}{${sub()}}',
      6 => '\\text{t \$${sub()}\$}',
      7 => '${sub()} $cmd ${sub()}',
      _ => '${sub()}${sub()}',
    };
  }

  for (final seed in [1, 2, 3]) {
    test('seed $seed', () {
      final rnd = Random(seed);
      final failures = <String>[];
      for (var i = 0; i < 600; i++) {
        final tex = formula(rnd, 3);
        try {
          final r = parseLatex(tex);
          renderLatex(tex);
          renderLatex(
            tex,
            layoutOptions: const LayoutOptions(displayMode: true, maxWidth: 6),
          );
          toSpeech(r);
          renderLatex(toLatex(r));
          if (i % 20 == 0) {
            for (var k = 1; k < tex.length; k += 3) {
              renderLatex(
                tex.substring(0, k),
                parseOptions: const ParseOptions(streaming: true),
              );
            }
          }
        } catch (e) {
          failures.add('$tex: $e');
        }
      }
      expect(failures, isEmpty);
    });
  }
}
