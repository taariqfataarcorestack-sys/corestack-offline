import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

/// Parses and lays out [tex] with a time budget, checking it finishes in
/// a few seconds whatever the input does.
(ParseResult, MathLayout) _render(
  String tex, {
  ParseOptions options = const ParseOptions(timeBudget: Duration(seconds: 2)),
}) {
  final w = Stopwatch()..start();
  final r = parseLatex(tex, options: options);
  final l = layoutFormula(r);
  toLatex(r);
  toSpeech(r);
  expect(w.elapsed, lessThan(const Duration(seconds: 5)), reason: tex);
  return (r, l);
}

List<String> _codes(ParseResult r) => [for (final d in r.errors) d.code];

void main() {
  group('runaway expansion stops on the tokens it produces', () {
    for (final tex in [
      r'\def\a#1{\a{#1#1}}\a x',
      r'\newcommand\a[1]{\a{#1#1}}\a x',
      r'\newcommand{\a}[1]{\a{#1#1}}\a x',
    ]) {
      test(tex, () {
        final (r, l) = _render(tex);
        expect(_codes(r), ['maxTokens'], reason: tex);
        // The formula renders, an error node where it stopped.
        expect(r.root.nodes.last, isA<ErrorNode>());
        expect(l.width, greaterThan(0));
      });
    }

    test(r'22 \edef doublings', () {
      final tex = '\\edef\\b{x}${r'\edef\b{\b\b}' * 22}\\b';
      final (r, _) = _render(tex);
      expect(_codes(r), ['maxTokens']);
    });

    test(r'\xdef doublings', () {
      final tex = '\\xdef\\b{x}${r'\xdef\b{\b\b}' * 30}\\b';
      expect(_codes(_render(tex).$1), ['maxTokens']);
    });

    test('the time budget holds without a token limit', () {
      final w = Stopwatch()..start();
      final r = parseLatex(
        r'\def\a#1{\a{#1#1}}\a x',
        options: const ParseOptions(
          maxTokens: 1000000000000,
          timeBudget: Duration(milliseconds: 50),
        ),
      );
      // One expansion may double its argument: the budget is checked by
      // the tokens produced, so it stops before memory runs out.
      expect(w.elapsed, lessThan(const Duration(seconds: 5)));
      expect(_codes(r), anyOf(equals(['timeBudget']), equals(['maxExpand'])));
    });

    test('maxTokens is an option', () {
      final r = parseLatex(
        r'\def\a{xxxxxxxxxx}\a\a\a',
        options: const ParseOptions(maxTokens: 25),
      );
      expect(_codes(r), ['maxTokens']);
      expect(
        parseLatex(
          r'\def\a{xxxxxxxxxx}\a\a',
          options: const ParseOptions(maxTokens: 25),
        ).errors,
        isEmpty,
      );
      expect(
        const ParseOptions(maxTokens: 5),
        isNot(const ParseOptions(maxTokens: 6)),
      );
    });

    test('a limit inside a group still shows an error node', () {
      final r = parseLatex(r'x{\def\a{\a}\a}y');
      expect(_codes(r), ['maxExpand']);
      expect(r.root.nodes.whereType<ErrorNode>(), hasLength(1));
    });
  });

  group('spans are limited to the columns there are', () {
    test(r'\multicolumn', () {
      final (r, l) = _render(
        r'\begin{array}{cc}\multicolumn{100000000}{c}{a}\\b&c\end{array}',
      );
      expect(_codes(r), ['multicolumnTooWide']);
      expect(l.width, lessThan(10));
      expect(toLatex(r), contains(r'\multicolumn{2}'));
    });

    test(r'\multicolumn{100000} in a matrix', () {
      final (r, l) = _render(
        r'\begin{matrix}\multicolumn{100000}{c}{a}\end{matrix}',
      );
      expect(_codes(r), ['multicolumnTooWide']);
      expect(l.width, lessThan(20));
    });

    test(r'\hdotsfor', () {
      final (r, l) = _render(
        r'\begin{matrix}a&b\\\hdotsfor{100000000}\end{matrix}',
      );
      expect(_codes(r), ['multicolumnTooWide']);
      expect(l.width, lessThan(20));
    });

    test('spans that fit are kept', () {
      final r = parseLatex(
        r'\begin{array}{ccc}\multicolumn{2}{c}{a}&b\\x&y&z\end{array}',
      );
      expect(r.errors, isEmpty);
      expect(toLatex(r), contains(r'\multicolumn{2}'));
    });

    test('a zero or negative count is one column', () {
      for (final tex in [
        r'\begin{array}{cc}\multicolumn{-5}{c}{a}&b\\c&d\end{array}',
        r'\begin{array}{cc}\multicolumn{0}{c}{a}&b\\c&d\end{array}',
        r'\begin{array}{cc}\hdotsfor{-3}&b\\c&d\end{array}',
      ]) {
        expect(_codes(_render(tex).$1), ['invalidMulticolumn'], reason: tex);
      }
    });

    test(r'\hdotsfor with a negative factor draws no endless dots', () {
      for (final f in ['-1.668', '-1.6679', '-100']) {
        _render('\\begin{array}{cc}\\hdotsfor[$f]{2}\\\\c&d\\end{array}');
      }
    });

    test(r'\cline past any integer', () {
      final (r, _) = _render(
        r'\begin{array}{cc}a\\\cline{1-99999999999999999999999}b\end{array}',
      );
      expect(_codes(r), ['invalidCline']);
    });
  });

  group(r'lengths stop at \maxdimen', () {
    const maxDimen = 1638.4; // em at 10pt

    test(r'\kern', () {
      final (r, l) = _render(r'\kern 99999999999999999999em');
      expect(_codes(r), ['dimensionTooLarge']);
      expect(l.width, lessThanOrEqualTo(maxDimen));
      final latex = toLatex(r);
      expect(latex, isNot(contains('9223372036854775807')));
      expect(latex, contains('1638.399999em'));
    });

    test(r'\rule', () {
      final (r, l) = _render(r'\rule{100000cm}{1pt}');
      expect(_codes(r), ['dimensionTooLarge']);
      expect(l.width, lessThanOrEqualTo(maxDimen));
    });

    test(r'\arraystretch', () {
      final (r, l) = _render(
        r'\def\arraystretch{1e300}\begin{array}{c}a\\b\end{array}',
      );
      expect(_codes(r), ['dimensionTooLarge']);
      expect(l.height + l.depth, lessThan(4 * maxDimen));
    });

    test('numbers: factors, skews, root nudges', () {
      for (final tex in [
        r'\hdotsfor[1e300]{2}',
        r'\skew{1e300}\hat{a}',
        r'\sqrt[\leftroot{1e300}a]{b}',
      ]) {
        final (r, l) = _render(tex);
        expect(_codes(r), ['dimensionTooLarge'], reason: tex);
        expect(l.width, lessThanOrEqualTo(maxDimen + 10), reason: tex);
        expect(toLatex(r), isNot(contains('9223372036854775807')));
      }
    });

    test('paragraph columns, tables and graphics', () {
      for (final tex in [
        r'\begin{array}{p{99999cm}}a\end{array}',
        r'\genfrac{(}{)}{99999cm}{0}{a}{b}',
      ]) {
        final (r, l) = _render(tex);
        expect(_codes(r), contains('dimensionTooLarge'), reason: tex);
        expect(l.width, lessThanOrEqualTo(maxDimen + 10), reason: tex);
      }
    });

    test('maxSize below \\maxdimen warns and clamps', () {
      final (r, l) = _render(
        r'\rule{100cm}{1pt}',
        options: const ParseOptions(maxSize: 10),
      );
      expect(r.errors, isEmpty);
      expect(r.diagnostics.map((d) => (d.code, d.severity)), [
        ('dimensionTooLarge', Severity.warning),
      ]);
      expect(l.width, lessThanOrEqualTo(10.01));
    });

    test('lengths a program builds are clamped in layout too', () {
      final l = layoutFormula(
        ParseResult(
          source: parseLatex('x').source,
          root: const RowNode(SourceSpan(0, 1), [
            SpaceNode(SourceSpan(0, 1), width: Dimension(1e300, LengthUnit.em)),
          ]),
          diagnostics: const [],
        ),
      );
      expect(l.width, lessThanOrEqualTo(maxDimen));
    });

    test('LaTeX output has no exponents', () {
      expect(
        const Dimension(1e20, LengthUnit.em).toString(),
        '100000000000000000000em',
      );
      expect(const Dimension(1e-7, LengthUnit.pt).toString(), '0pt');
      expect(const Dimension(-0.5, LengthUnit.mu).toString(), '-0.5mu');
      expect(const Dimension(3, LengthUnit.pt).toString(), '3pt');
    });
  });

  group('empty symbols take scripts', () {
    for (final tex in [
      r'\textcompwordmark_i',
      r'\textcompwordmark^2',
      r'\textcapitalcompwordmark^2',
      r'\textascendercompwordmark_i^2',
      r'\mathop{\textcompwordmark}',
      r'\mathop{\textcompwordmark}\limits^2',
    ]) {
      test(tex, () => _render(tex));
    }
  });

  test(r'text on both sides of \over stays on its side', () {
    final r = parseLatex(r'\text{ab\over cd}');
    final latex = toLatex(r);
    expect(latex, contains('ab'));
    expect(latex, contains('cd'));
    expect(latex, isNot(contains('abcd')));
    _render(
      r'\mathop{\csname\smash{##\substack{\overset{\choose\boxed{\hline'
      r'\let\a\b\tag{\middle|\pdv{\d\c\romannumeral\char"\a-3\expandafter'
      r'\over',
    );
  });
}
