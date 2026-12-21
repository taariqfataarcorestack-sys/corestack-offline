import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

String dump(String input, {ParseOptions options = const ParseOptions()}) =>
    parseLatex(input, options: options).dump();

/// The same formula written without macros.
void same(String withMacros, String expanded) {
  expect(dump(withMacros), dump(expanded), reason: withMacros);
}

void main() {
  group('definitions', () {
    test(r'\def with parameters', () {
      same(r'\def\sq#1{#1^2}\sq{x}+\sq y', 'x^2+y^2');
    });

    test(r'\def with delimited parameters', () {
      same(r'\def\p#1,#2.{(#1;#2)}\p a,b.', '(a;b)');
    });

    test(r'\def local to its group, \gdef global', () {
      final local = parseLatex(r'{\def\x{a}}\x y');
      expect(local.hasErrors, isTrue);
      same(r'{\gdef\x{a}}\x', '{}a');
      same(r'{\global\def\x{a}}\x', '{}a');
    });

    test(r'\edef expands its body at definition time', () {
      same(r'\def\a{x}\edef\b{\a}\def\a{y}\b', 'x');
    });

    test(r'\let copies the current meaning', () {
      same(r'\def\a{x}\let\b\a\def\a{y}\b\a', 'xy');
      same(r'\let\f\frac\f12', r'\frac12');
      same(r'\let\b=\alpha \b', r'\alpha');
    });

    test(r'\newcommand with an optional argument', () {
      same(r'\newcommand{\p}[2][a]{#1+#2}\p{b}\p[c]{d}', 'a+bc+d');
      same(r'\newcommand\q{Q}\q', 'Q');
    });

    test(r'\newcommand over an existing command warns but defines', () {
      final r = parseLatex(r'\newcommand{\alpha}{A}\alpha');
      expect(r.hasErrors, isFalse);
      expect(r.diagnostics.single.code, 'redefinition');
      expect(r.dump(), dump('A'));
    });

    test(r'\providecommand keeps an existing definition', () {
      same(r'\providecommand{\alpha}{A}\alpha', r'\alpha');
      same(r'\providecommand{\zz}{Z}\zz', 'Z');
    });

    test(r'\DeclareMathOperator', () {
      same(r'\DeclareMathOperator{\sgn}{sgn}\sgn x', r'\operatorname{sgn}x');
      same(
        r'\DeclareMathOperator*{\esup}{ess}\esup_x',
        r'\operatorname*{ess}_x',
      );
    });

    test(r'\DeclarePairedDelimiter', () {
      same(
        r'\DeclarePairedDelimiter{\abs}{\lvert}{\rvert}\abs*{x}',
        r'\left\lvert x\right\rvert',
      );
      same(
        r'\DeclarePairedDelimiter{\abs}{\lvert}{\rvert}\abs[\big]{x}',
        r'\bigl\lvert{x}\bigr\rvert',
      );
    });

    test('macros from options', () {
      same2(
        dump(
          r'\RR',
          options: const ParseOptions(macros: {r'\RR': r'\mathbb{R}'}),
        ),
        dump(r'\mathbb{R}'),
      );
      same2(
        dump(r'\f{x}', options: const ParseOptions(macros: {r'\f': r'#1^2'})),
        dump('x^2'),
      );
    });
  });

  group('expansion control', () {
    test(r'\expandafter', () {
      same(r'\def\a{\b}\def\b{c}\expandafter\def\a{x}\b', 'x');
    });

    test(r'\@ifstar and \@ifnextchar', () {
      same(r'\def\s{\@ifstar{S}{N}}\s*\s', 'SN');
      same(r'\def\n{\@ifnextchar[{B}{N}}\n[\n', 'B[N');
    });

    test(r'\char', () {
      same(r'\char65 \char"42 \char`C', 'ABC');
    });

    test(r'\char makes a plain character, never a special one', () {
      final r = parseLatex(r'\char"26');
      expect(r.hasErrors, isFalse);
      expect(r.dump(), contains('text="&"'));
    });
  });

  group('sharing across formulas', () {
    test(r'a shared table keeps \gdef between parses', () {
      final table = newMacroTable();
      parseLatex(r'\gdef\v{\vec{v}}', macros: table);
      expect(parseLatex(r'\v', macros: table).dump(), dump(r'\vec{v}'));
    });

    test('without globalGroup local definitions do not leak', () {
      final table = newMacroTable();
      parseLatex(r'\def\w{w}', macros: table);
      expect(parseLatex(r'\w y', macros: table).hasErrors, isTrue);
    });

    test('with globalGroup top-level definitions persist', () {
      final table = newMacroTable();
      const opts = ParseOptions(globalGroup: true);
      parseLatex(r'\def\w{w}', macros: table, options: opts);
      expect(parseLatex(r'\w', macros: table, options: opts).dump(), dump('w'));
    });
  });

  group('limits', () {
    test('infinite recursion stops with a diagnostic, not a crash', () {
      final r = parseLatex(r'\def\a{\a}\a');
      expect(r.errors.single.code, 'maxExpand');
    });

    test('exponential expansion stops', () {
      final r = parseLatex(r'\def\a{\a\a}\a');
      expect(r.errors.any((d) => d.code == 'maxExpand'), isTrue);
    });

    test('maxExpand is configurable', () {
      final r = parseLatex(
        r'\def\a{x}\a\a\a',
        options: const ParseOptions(maxExpand: 2),
      );
      expect(r.errors.any((d) => d.code == 'maxExpand'), isTrue);
    });
  });

  group('TeX primitives', () {
    test('\\bgroup and \\egroup are braces', () {
      expect(toLatex(parseLatex(r'\bgroup a+b \egroup')), '{a+b}');
      expect(toLatex(parseLatex(r'x^\bgroup 2\egroup')), 'x^{2}');
    });

    test('\\long is accepted before a definition', () {
      for (final s in [
        r'\long\def\f#1{#1^2}\f{x}',
        r'\global\long\def\f#1{#1^2}\f{x}',
        r'\long\global\def\f#1{#1^2}\f{x}',
      ]) {
        final r = parseLatex(s);
        expect(r.errors, isEmpty, reason: s);
        expect(toLatex(r), 'x^{2}', reason: s);
      }
    });

    test('debugging commands typeset nothing', () {
      for (final s in [
        r'\show\alpha x',
        r'\message{hi} x',
        r'\errmessage{no} x',
      ]) {
        final r = parseLatex(s);
        expect(r.errors, isEmpty, reason: s);
        expect(toLatex(r), 'x', reason: s);
      }
    });

    test('texvc arrows and symbols', () {
      for (final (name, char) in [
        (r'\plusmn', '±'),
        (r'\Dagger', '‡'),
        (r'\lrarr', '↔'),
        (r'\lrArr', '⇔'),
        (r'\Lrarr', '⇔'),
      ]) {
        final r = parseLatex(name);
        expect(r.errors, isEmpty, reason: name);
        expect(
          renderLatex(name).items.whereType<GlyphItem>(),
          isNotEmpty,
          reason: '$name ($char)',
        );
      }
    });
  });

  test('a MacroTable made directly has the built-in macros', () {
    final macros = MacroTable();
    final r = parseLatex(r'a \pmod{2} \braket{x} \dots', macros: macros);
    expect(r.errors, isEmpty);
    // Definitions still carry over between parses.
    parseLatex(r'\gdef\twice#1{#1#1}', macros: macros);
    expect(parseLatex(r'\twice{x}', macros: macros).errors, isEmpty);
  });
}

void same2(String a, String b) => expect(a, b);
