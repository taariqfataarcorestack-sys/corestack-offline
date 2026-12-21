import 'package:test/test.dart';
import 'package:val_latex/advanced.dart';
import 'package:val_latex/val_latex.dart';

import 'corpus/corpus.dart';

void main() {
  group('corpus', () {
    test('every formula parses without errors', () {
      for (final formula in corpus) {
        final r = parseLatex(formula);
        expect(r.errors, isEmpty, reason: formula);
        expect(r.incomplete, isFalse, reason: formula);
      }
    });

    test('every prefix of every formula parses without errors', () {
      for (final formula in corpus) {
        for (var i = 1; i < formula.length; i++) {
          final c = formula.codeUnitAt(i);
          if (c >= 0xDC00 && c <= 0xDFFF) continue; // inside a surrogate pair
          final prefix = formula.substring(0, i);
          final r = parseLatex(
            prefix,
            options: const ParseOptions(streaming: true),
          );
          expect(r.errors, isEmpty, reason: prefix);
        }
      }
    });

    test('parsing is deterministic', () {
      for (final formula in corpus) {
        expect(parseLatex(formula).dump(), parseLatex(formula).dump());
      }
    });
  });

  group('tables', () {
    test('every math symbol command parses to its symbol', () {
      for (final entry in mathSymbols.entries) {
        final r = parseLatex(entry.key);
        expect(r.hasErrors, isFalse, reason: entry.key);
        expect(r.dump(), contains(entry.value.text), reason: entry.key);
      }
    });

    test('every text symbol command parses in text mode', () {
      for (final entry in textSymbols.entries) {
        final r = parseLatex('\\text{${entry.key}}');
        expect(r.diagnostics, isEmpty, reason: entry.key);
      }
    });

    test('every accent, brace, arrow and named operator parses', () {
      for (final name in [
        ...accents.keys,
        ...braces.keys,
        ...extensibleArrows,
        ...namedOperators.keys,
      ]) {
        final r = parseLatex('$name{x}');
        expect(r.hasErrors, isFalse, reason: name);
      }
    });

    test('every named colour parses', () {
      for (final name in namedColors.keys) {
        expect(
          parseLatex('\\textcolor{$name}{x}').hasErrors,
          isFalse,
          reason: name,
        );
      }
    });
  });
}
