import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

import 'corpus/nfc_vectors.dart';

void main() {
  test('NFC matches Unicode (vectors from Python unicodedata)', () {
    final failures = <String>[];
    for (final (input, expected) in nfcVectors) {
      final got = parseLatex(input).source.text;
      if (got != expected) {
        failures.add(
          '${input.runes.map((r) => r.toRadixString(16))} → '
          '${got.runes.map((r) => r.toRadixString(16))}, want '
          '${expected.runes.map((r) => r.toRadixString(16))}',
        );
      }
    }
    expect(failures, isEmpty, reason: failures.take(10).join('\n'));
  });

  test('spans map back through composition', () {
    // `e` + combining acute becomes é (one code unit).
    final r = parseLatex('e\u0301+x');
    expect(r.source.text, 'é+x');
    final x = r.root.nodes.last;
    expect(r.source.text.substring(x.span.start, x.span.end), 'x');
    final original = r.originalSpan(x.span);
    expect(r.source.original.substring(original.start, original.end), 'x');
    final e = r.originalSpan(r.root.nodes.first.span);
    expect(e.start, 0);
  });

  test('line endings and NFC together', () {
    final r = parseLatex('a\r\nx\u0308 = y');
    expect(r.source.text, 'a\nẍ = y');
    final y = r.root.nodes.last;
    final o = r.originalSpan(y.span);
    expect(r.source.original.substring(o.start, o.end), 'y');
  });

  test('ASCII is untouched and cheap', () {
    const s = r'\frac{a}{b} + \sqrt{x}';
    expect(identical(parseLatex(s).source.text, s), isTrue);
  });
}
