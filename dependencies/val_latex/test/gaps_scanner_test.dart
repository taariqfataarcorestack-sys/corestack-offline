import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

List<String> scan(
  String s, {
  bool streaming = false,
  bool markdown = true,
  bool spacedDollars = false,
}) => MathScanner(
  streaming: streaming,
  markdown: markdown,
  spacedDollars: spacedDollars,
).scan(s).map((e) => e.toString()).toList();

/// The formulas found, as `inline:tex` / `display:tex`.
List<String> math(String s, {bool streaming = false, bool doubled = false}) => [
  for (final m in MathScanner(
    delimiters: [
      ...MathDelimiter.standard,
      if (doubled) ...MathDelimiter.doubled,
    ],
    streaming: streaming,
  ).scan(s))
    if (m is MathSegment) '${m.display ? 'display' : 'inline'}:${m.tex}',
];

void main() {
  group('a dollar that could open a formula is not inside one', () {
    test('prices before a formula', () {
      expect(math(r'It costs $5 while $x$ is unknown.'), ['inline:x']);
      expect(math(r'$100 is $x$ dollars'), ['inline:x']);
      expect(math(r'US$5 and $x$'), ['inline:x']);
      expect(math(r'Costs $5–$10 and $x$'), ['inline:x']);
      expect(math(r'Between $5 and $10$, x.'), ['inline:10']);
      expect(scan(r'Two prices $5-$10 range'), [
        r'Text(Two prices $5-$10 range)',
      ]);
    });

    test('a dollar inside braces or escaped is still inside', () {
      expect(math(r'$\text{a $b$ c}$'), [r'inline:\text{a $b$ c}']);
      expect(math(r'$\$5 + x$'), [r'inline:\$5 + x']);
      // A `$` with a space after it cannot open, so the formula goes on.
      expect(math(r'$a $ b$'), [r'inline:a $ b']);
    });

    test('a long text of prices scans in linear time', () {
      final text = r'$5 $x $ ' * 20000;
      final sw = Stopwatch()..start();
      const MathScanner().scan(text);
      const MathScanner(streaming: true).scan(text);
      expect(sw.elapsed, lessThan(const Duration(seconds: 2)));
    });
  });

  group('adjacent and unbalanced dollars', () {
    test(r'$a$$b$ is two formulas', () {
      expect(math(r'$a$$b$'), ['inline:a', 'inline:b']);
      expect(math(r'Two adjacent $a$$b$ formulas.'), ['inline:a', 'inline:b']);
    });

    test(r'$$x$ is text', () {
      expect(scan(r'$$x$'), [r'Text($$x$)']);
      expect(scan(r'$$a$ b$'), [r'Text($$a$ b$)']);
      expect(scan(r'$$$$'), [r'Text($$$$)']);
    });

    test('display math still wins', () {
      expect(math(r'$$ a $$b$$'), ['display: a ']);
      expect(math(r'$a $$b$$'), ['display:b']);
    });

    test('an even run of backslashes escapes nothing', () {
      expect(scan(r'Escaped \\$x$ hmm'), [
        r'Text(Escaped \\)',
        'Math(inline: x)',
        'Text( hmm)',
      ]);
      expect(scan(r'\\\$x$'), [r'Text(\\$x$)']);
      // Before anything else the last backslash is read as usual.
      expect(math(r'a\\\(x\)'), ['inline:x']);
      expect(math(r'a\\(x\)'), ['inline:x']);
    });
  });

  group('bare environments', () {
    for (final env in [
      'cases',
      'matrix',
      'pmatrix',
      'bmatrix',
      'Bmatrix',
      'vmatrix',
      'Vmatrix',
      'smallmatrix',
      'aligned',
      'gathered',
      'split',
      'multline',
      'multline*',
      'gather',
      'gather*',
      'flalign',
      'flalign*',
      'eqnarray',
      'eqnarray*',
      'cases*',
      'dcases',
      'rcases',
    ]) {
      test(env, () {
        final tex = '\\begin{$env} a & b \\\\ c & d \\end{$env}';
        expect(math('see $tex ok'), ['display:$tex']);
      });
    }

    test('array and alignedat with their argument', () {
      expect(math(r'\begin{array}{cc} 1 & 2 \end{array}'), [
        r'display:\begin{array}{cc} 1 & 2 \end{array}',
      ]);
      expect(math(r'\begin{alignedat}{2} a &= b \end{alignedat}'), [
        r'display:\begin{alignedat}{2} a &= b \end{alignedat}',
      ]);
    });

    test('the same environment nested', () {
      const s = r'\begin{align}a\begin{align}b\end{align}\end{align}';
      expect(math(s), ['display:$s']);
    });

    test('streaming: a half-typed begin is withheld', () {
      for (final p in [r'\', r'\be', r'\begin{', r'\begin{pmat']) {
        final segs = const MathScanner(streaming: true).scan('Then $p');
        expect(segs.first.toString(), 'Text(Then )', reason: p);
        expect(segs.last, isA<MathSegment>(), reason: p);
        expect((segs.last as MathSegment).tex, isEmpty, reason: p);
      }
      expect(scan(r'a \begin{figu', streaming: true), [r'Text(a \begin{figu)']);
    });
  });

  group('doubled delimiters', () {
    test('are off by default', () {
      expect(math(r'\\[ x^2 \\]'), isEmpty);
      expect(math(r'\\( \\frac{a}{b} \\)'), isEmpty);
    });

    test(r'\\[ … \\] and \\( … \\)', () {
      expect(math(r'\\[ x^2 \\]', doubled: true), ['display: x^2 ']);
      expect(math(r'\\( x \\)', doubled: true), ['inline: x ']);
    });

    test('the inside is halved when every backslash is doubled', () {
      expect(math(r'\\( \\frac{a}{b} \\\\ c \\)', doubled: true), [
        r'inline: \frac{a}{b} \\ c ',
      ]);
      expect(math(r'\\( \frac{a}{b} \\)', doubled: true), [
        r'inline: \frac{a}{b} ',
      ]);
    });

    test('a line break with a skip outside math stays text', () {
      expect(math(r'one \\[2pt] two', doubled: true), isEmpty);
    });

    test('streaming', () {
      expect(math(r'see \\[ x^', streaming: true, doubled: true), [
        'display: x^',
      ]);
    });
  });

  group('Markdown', () {
    test('tilde fences', () {
      expect(math('~~~\n\$x\$\n~~~\nand \$y\$'), ['inline:y']);
    });

    test('fences close only on a fence line of their own', () {
      expect(math('```\n\$a\$ ``` \$b\$\n```\n\$c\$'), ['inline:c']);
      expect(math('````\n```\n\$a\$\n````\n\$c\$'), ['inline:c']);
    });

    test('an unclosed fence runs to the end', () {
      expect(math('```latex\n\\frac{a}{b} \$x\$'), isEmpty);
      expect(math('```latex\n\\frac{a}{b} \$x\$', streaming: true), isEmpty);
    });

    test('code spans close on a run of the same length', () {
      expect(math(r'``code with ` tick $x$`` and $y$'), ['inline:y']);
      expect(math(r'Math $a$ and ```inline $b$``` and $c$'), [
        'inline:a',
        'inline:c',
      ]);
    });

    test(
      'an unclosed code span is text, but hides the rest while streaming',
      () {
        expect(math(r'Unclosed `tick and $x$'), ['inline:x']);
        expect(math(r'Unclosed `tick and $x$', streaming: true), isEmpty);
        expect(math('A `tick\n\nand \$x\$', streaming: true), ['inline:x']);
      },
    );

    test('indented code', () {
      expect(math('    \$indented code\$'), isEmpty);
      expect(math('Text\n\n    \$a\$\n\n\tb \$c\$\nback \$d\$'), ['inline:d']);
      // Without a blank line, the indent continues the paragraph.
      expect(math('Text\n    \$a\$'), ['inline:a']);
    });

    test('indented lines in a list are content, not code', () {
      expect(math('1. Step:\n\n    \$\$x = 1\$\$'), ['display:x = 1']);
      expect(math('- a\n\n  more\n\n    \$b\$'), ['inline:b']);
    });

    test('HTML comments', () {
      expect(math(r'<!-- $x$ --> $y$'), ['inline:y']);
      expect(math('<!-- \$x\$'), isEmpty);
      expect(math(r'a <!-- $x$'), ['inline:x']);
      expect(math(r'a <!-- $x$', streaming: true), isEmpty);
    });

    test('block quotes: the markers are not part of the formula', () {
      expect(math('> \$\$\n> a = b\n> \$\$'), ['display:\na = b\n']);
      expect(math('> > \$\$\n> > a\n> > \$\$'), ['display:\na\n']);
      expect(math('> Quote:\n> \\begin{aligned}\n> a &= b\n> \\end{aligned}'), [
        'display:\\begin{aligned}\na &= b\n\\end{aligned}',
      ]);
      // A lazy line keeps its text.
      expect(math('> \$\$\na = b\n> \$\$'), ['display:\na = b\n']);
      // Not quoted: `>` is math.
      expect(math('\$\$\n> a\n\$\$'), ['display:\n> a\n']);
    });

    test('off, none of it applies', () {
      expect(scan('~~~\n\$x\$\n~~~', markdown: false), [
        'Text(~~~\\n)',
        'Math(inline: x)',
        'Text(\\n~~~)',
      ]);
    });
  });

  group('streaming formulas that start with a digit', () {
    test('become math once they are clearly math', () {
      expect(math(r'$5 \times', streaming: true), [r'inline:5 \times']);
      expect(math(r'$2^', streaming: true), ['inline:2^']);
      expect(math(r'$2x = ', streaming: true), ['inline:2x = ']);
      expect(math(r'$1{,}0', streaming: true), ['inline:1{,}0']);
    });

    test('prices stay text', () {
      for (final p in [r'$5', r'$5 ', r'$3.50 each', r'$5/month', r'$5-']) {
        expect(math('It costs $p', streaming: true), isEmpty, reason: p);
      }
    });

    test('every prefix of a formula is math once a command arrives', () {
      const full = r'So $5 \times 3 = 15$ here';
      final at = full.indexOf(r'\t') + 2;
      for (var p = at; p <= full.length; p++) {
        expect(
          math(full.substring(0, p), streaming: true),
          hasLength(1),
          reason: full.substring(0, p),
        );
      }
    });
  });

  group('spacedDollars', () {
    test('off by default (Pandoc)', () {
      expect(math(r'Formula $ x + y $ with spaces inside.'), isEmpty);
    });

    test('on, spaces inside are accepted', () {
      expect(scan(r'Formula $ x + y $ with spaces.', spacedDollars: true), [
        'Text(Formula )',
        'Math(inline:  x + y )',
        'Text( with spaces.)',
      ]);
      expect(scan(r'$ $', spacedDollars: true), [r'Text($ $)']);
      expect(scan(r'It costs $5 and $10.', spacedDollars: true), [
        r'Text(It costs $5 and $10.)',
      ]);
    });
  });
}
