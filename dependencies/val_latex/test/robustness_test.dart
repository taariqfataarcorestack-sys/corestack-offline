import 'dart:math';

import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';
import 'package:val_latex/val_latex.dart' as val_latex;

void main() {
  group('error recovery', () {
    test('unknown command becomes an error node, the rest still parses', () {
      final r = parseLatex(r'a + \zzz + b');
      expect(r.errors.single.code, 'undefinedControlSequence');
      expect(r.root.nodes, hasLength(5));
      expect(r.root.nodes[2], isA<ErrorNode>());
    });

    test('unmatched } and misplaced & are reported and skipped', () {
      // (A top-level & lays the formula out as an alignment: this one is
      // in a group.)
      final r = parseLatex('a}b{&c}');
      expect(r.errors.map((e) => e.code), ['extraBrace', 'misplacedAlignment']);
      expect(
        r.dump(),
        allOf(contains('"a"'), contains('"b"'), contains('"c"')),
      );
    });

    test(r'\right without \left', () {
      expect(parseLatex(r'a \right) b').errors.single.code, 'unmatchedRight');
    });

    test('missing argument', () {
      expect(parseLatex(r'{\frac}').errors.first.code, 'missingArgument');
    });

    test('throwOnError throws the first error', () {
      expect(
        () => parseLatex(
          r'\zzz',
          options: const ParseOptions(throwOnError: true),
        ),
        throwsA(isA<LatexParseException>()),
      );
    });

    test('strict error turns non-strict input into an error', () {
      const opts = ParseOptions(strict: Strict.error);
      expect(parseLatex(r'\textdollar', options: opts).hasErrors, isTrue);
      expect(parseLatex(r'\textdollar').hasErrors, isFalse);
      expect(
        parseLatex(
          r'\textdollar',
          options: const ParseOptions(strict: Strict.ignore),
        ).diagnostics,
        isEmpty,
      );
    });

    test('strict callback decides per code', () {
      final codes = <String>[];
      parseLatex(
        r'\textdollar',
        options: ParseOptions(
          strictCallback: (code, _) {
            codes.add(code);
            return Strict.ignore;
          },
        ),
      );
      expect(codes, ['textSymbolInMath']);
    });

    test('diagnostics format with a caret excerpt', () {
      const src = r'x + \zzz';
      final d = parseLatex(src).errors.single;
      expect(
        d.format(src),
        'Undefined control sequence: \\zzz\nx + \\zzz\n    ^^^^',
      );
    });

    test('diagnostics format at the very start and past the end', () {
      const src = r'\zzz + x';
      final d = parseLatex(src).errors.single;
      expect(
        d.format(src),
        'Undefined control sequence: \\zzz\n\\zzz + x\n^^^^',
      );
      // A shorter source than the one parsed must not throw either.
      expect(d.format(''), startsWith('Undefined control sequence'));
    });
  });

  group('"did you mean" guesses', () {
    // A different undefined command for each i: \qb, \qc, … \qab, …
    String unknown(int i) {
      final name = StringBuffer(r'\q');
      for (var n = i; n > 0; n ~/= 26) {
        name.writeCharCode(0x61 + n % 26);
      }
      return name.toString();
    }

    test('a repeated typo keeps its guess', () {
      final r = parseLatex(List.filled(200, r'\alpah').join(' '));
      expect(r.errors, hasLength(200));
      final messages = r.errors.map((e) => e.message).toSet();
      expect(messages, hasLength(1));
      expect(messages.single, contains('did you mean'));
    });

    test('garbled input with many unknown names stops guessing', () {
      final names = [for (var i = 1; i <= 100; i++) unknown(i)];
      final first = parseLatex('\\alpah ${names.join(' ')}').errors.first;
      expect(first.message, contains('did you mean'));
      final last = parseLatex('${names.join(' ')} \\alpah').errors.last;
      expect(last.message, r'Undefined control sequence: \alpah');
    });

    test('thousands of unknown names parse quickly', () {
      final source = [for (var i = 1; i <= 5000; i++) unknown(i)].join(' ');
      final watch = Stopwatch()..start();
      parseLatex(source, options: const ParseOptions(maxTokens: 1 << 20));
      expect(watch.elapsedMilliseconds, lessThan(1000));
    }, testOn: 'vm');
  });

  group('deep input stops at maxNesting instead of overflowing the stack', () {
    final inputs = {
      'color switches': r'\color{red}x' * 3000,
      'font switches': r'\bf x' * 3000,
      'style switches': r'\displaystyle x' * 3000,
      'size switches': r'\large x' * 3000,
      'double superscripts': '${'a^' * 3000}a',
      'double subscripts': '${'a_' * 3000}a',
      'carets': 'x${'^' * 3000}',
      "primes after superscripts": "x${"^2'" * 3000}",
    };
    for (final MapEntry(key: name, value: source) in inputs.entries) {
      test(name, () {
        final result = parseLatex(source);
        expect(result.errors.map((e) => e.code), contains('maxNesting'));
        expect(() => layoutFormula(result), returnsNormally);
        expect(() => toLatex(result), returnsNormally);
      });
    }
  });

  group('streaming (incomplete input)', () {
    ParseResult parseLatex(
      String source, {
      ParseOptions options = const ParseOptions(streaming: true),
    }) => val_latex.parseLatex(source, options: options);

    test('unclosed group is incomplete, not an error', () {
      final r = parseLatex(r'\frac{a');
      expect(r.hasErrors, isFalse);
      expect(r.incomplete, isTrue);
    });

    test('half-typed command is a placeholder', () {
      final r = parseLatex(r'x + \fra');
      expect(r.hasErrors, isFalse);
      expect((r.root.nodes.last as IncompleteNode).partial, r'\fra');
    });

    test(r'\right at the end may still become \rightarrow', () {
      final r = parseLatex(r'a \right');
      expect(r.hasErrors, isFalse);
      expect(r.incomplete, isTrue);
    });

    test('an undefined command that no command starts with is an error', () {
      expect(parseLatex(r'x \qqqq').hasErrors, isTrue);
    });

    test('open environment', () {
      final r = parseLatex(r'\begin{pmatrix} a & b \\ c');
      expect(r.hasErrors, isFalse);
      expect((r.root.nodes.single as ArrayNode).incomplete, isTrue);
    });

    test('open \\left', () {
      final r = parseLatex(r'\left( x');
      expect(r.hasErrors, isFalse);
      expect((r.root.nodes.single as LeftRightNode).incomplete, isTrue);
    });

    test('macro with a cut-off argument expands only up to it', () {
      final r = parseLatex(r'\Set{x | x < \frac');
      expect(r.hasErrors, isFalse);
    });

    test('without streaming, unfinished input is an error', () {
      final r = val_latex.parseLatex(r'\frac{a');
      expect(r.errors.map((e) => e.code), contains('unexpectedEnd'));
    });

    test('ids of earlier nodes stay the same as input grows', () {
      final a = parseLatex(r'x + \frac{1}{');
      final b = parseLatex(r'x + \frac{1}{2} + y');
      expect(a.idOf(a.root.nodes.first), b.idOf(b.root.nodes.first));
      expect(a.idOf(a.root.nodes[2]), b.idOf(b.root.nodes[2]));
    });
  });

  group('limits', () {
    test('deep nesting stops cleanly, no stack overflow', () {
      final deep = '{' * 20000;
      final r = parseLatex(deep);
      expect(r.errors.any((e) => e.code == 'maxNesting'), isTrue);
    });

    test('deep nested fractions', () {
      final deep = r'\frac{' * 5000;
      final r = parseLatex(deep);
      expect(r.errors.any((e) => e.code == 'maxNesting'), isTrue);
    });

    test('node limit', () {
      final r = parseLatex(
        'x' * 1000,
        options: const ParseOptions(maxNodes: 100),
      );
      expect(r.errors.single.code, 'maxNodes');
    });

    test('time budget', () {
      final r = parseLatex(
        r'\def\a{x}' + r'\a' * 900,
        options: const ParseOptions(timeBudget: Duration.zero),
      );
      expect(r.errors.any((e) => e.code == 'timeBudget'), isTrue);
    });

    test('maxSize clamps em sizes', () {
      final r = parseLatex(
        r'\rule{100em}{1em}',
        options: const ParseOptions(maxSize: 10),
      );
      expect((r.root.nodes.single as RuleNode).width.value, 10);
    });
  });

  group('fuzzing', () {
    const pieces = [
      '{', '}', '[', ']', '^', '_', '&', r'\\', r'\\[', "'", '~', '#', //
      r'$', '%', ' ', '\n', 'x', '1', '+', '=', '(', ')', '|', 'س', 'é',
      r'\frac', r'\sqrt', r'\left(', r'\right)', r'\middle|', r'\left',
      r'\right', r'\over', r'\text{', r'\textbf', r'\mathbb', r'\color{red}',
      r'\begin{pmatrix}', r'\end{pmatrix}', r'\begin{array}{c|c}',
      r'\end{array}', r'\begin{aligned}', r'\end{aligned}', r'\begin{CD}',
      r'\end{CD}', '@>>>', '@V', r'\hline', r'\def\a#1{#1#1}', r'\a',
      r'\newcommand{\b}[1][x]{#1}', r'\b', r'\verb|', r'\tag{', r'\label{',
      r'\sum', r'\int', r'\limits', r'\nolimits', r'\not', r'\hspace{',
      r'\kern', 'em', 'pt', r'\operatorname*', r'\xrightarrow[', r'\overbrace',
      r'\substack{', r'\sideset{', r'\char', '"41', r'\let', r'\expandafter',
      r'\noexpand', r'\global', r'\gdef', r'\@ifstar', r'\href{', r'\(', r'\)',
      r'\cellcolor{', r'\multicolumn{', r'\cline{', r'\genfrac', r'\cfrac[',
      r'\mathchoice', r'\bigl', r'\dots', r'\bmod', r'\pmod', r'\Set{',
      r'\DeclareMathOperator', r'\DeclarePairedDelimiter', r'\raise', r'\root',
      r'\of', r'\penalty', r'\linebreak[', r'\rule[', r'\smash[', r'\enclose{',
    ];

    test('random input never throws', () {
      final random = Random(42);
      for (var i = 0; i < 3000; i++) {
        final b = StringBuffer();
        final n = random.nextInt(40);
        for (var j = 0; j < n; j++) {
          b.write(pieces[random.nextInt(pieces.length)]);
        }
        final input = b.toString();
        expect(() => parseLatex(input), returnsNormally, reason: input);
        expect(
          () => parseLatex(
            input,
            options: const ParseOptions(streaming: false, trust: true),
          ),
          returnsNormally,
          reason: input,
        );
      }
    });

    test('random characters never throw', () {
      final random = Random(7);
      const alphabet = r'\{}[]^_&$#%~ @<>|abc123+-=/\\ٱ٣ـًﷲ😀‍';
      for (var i = 0; i < 3000; i++) {
        final n = random.nextInt(30);
        final input = String.fromCharCodes(
          List.generate(
            n,
            (_) => alphabet.codeUnitAt(random.nextInt(alphabet.length)),
          ),
        );
        expect(() => parseLatex(input), returnsNormally, reason: input);
      }
    });
  });

  test('undefined commands suggest the nearest known one', () {
    String message(String s) => parseLatex(s).errors.first.message;
    expect(message(r'\farc{a}{b}'), endsWith(r'(did you mean \frac?)'));
    expect(message(r'\lamda x'), endsWith(r'(did you mean \lambda?)'));
    expect(message(r'\xyzzy x'), r'Undefined control sequence: \xyzzy');
    // User macros count too.
    expect(
      parseLatex(r'\def\mycmd{x} \mycnd y').errors.first.message,
      endsWith(r'(did you mean \mycmd?)'),
    );
  });

  test('timeBudget stops runaway macro expansion', () {
    final w = Stopwatch()..start();
    final r = parseLatex(
      r'\def\a{\a\a}\a',
      options: const ParseOptions(
        maxExpand: 1 << 30,
        maxTokens: 1000000000000,
        timeBudget: Duration(milliseconds: 20),
      ),
    );
    expect(w.elapsed, lessThan(const Duration(seconds: 2)));
    expect(r.errors.map((e) => e.code), contains('timeBudget'));
  });

  test('maxSize limits lengths in every unit', () {
    final l = renderLatex(
      r'\rule{1000cm}{1pt}',
      parseOptions: const ParseOptions(maxSize: 10),
    );
    expect(l.width, lessThanOrEqualTo(10.01));
  });

  test('empty matrix cells count towards maxNodes', () {
    final r = parseLatex(
      '\\begin{matrix}${'&' * 5000}\\end{matrix}',
      options: const ParseOptions(maxNodes: 1000),
    );
    expect(r.errors.map((e) => e.code), contains('maxNodes'));
  });

  test(r'\angln is the actuarial angle with n', () {
    expect(parseLatex(r'\angln').hasErrors, isFalse);
  });
}
