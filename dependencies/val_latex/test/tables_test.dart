import 'dart:math' as math;

import 'package:test/test.dart';
import 'package:val_latex/advanced.dart' show hyphenationPoints;
import 'package:val_latex/val_latex.dart';

ArrayNode table(String tex) {
  final r = parseLatex(tex);
  expect(r.diagnostics, isEmpty, reason: tex);
  return r.root.nodes.whereType<ArrayNode>().single;
}

double width(String tex) => renderLatex(tex).width;

void main() {
  group('tabular', () {
    test('cells are text, with math in \$…\$', () {
      final t = table(
        r'\begin{tabular}{lc} Mass of the electron & $9.11\times10^{-31}$ \end{tabular}',
      );
      expect(t.environment, 'tabular');
      final first = (t.rows.single.cells.first as RowNode).nodes.single;
      expect(first, isA<TextGroupNode>());
      final words = (first as TextGroupNode).body.nodes.single as TextNode;
      expect(words.text, 'Mass of the electron');
      // Math inside the text: \$…\$ holds math nodes, not text.
      final second = (t.rows.single.cells.last as RowNode).nodes.single;
      expect(second, isA<TextGroupNode>());
      expect(
        parseLatex(r'\begin{tabular}{c} $x^2$ \end{tabular}').dump(),
        contains('(scripts base:(sym text="x"'),
      );
    });

    test('spaces at the edges of cells do not count', () {
      expect(
        width(r'\begin{tabular}{ll} a & b \end{tabular}'),
        closeTo(width(r'\begin{tabular}{ll}a&b\end{tabular}'), 1e-9),
      );
    });

    test('a trailing \\\\ before the last rule adds no row', () {
      final t = table(
        r'\begin{tabular}{|c|} \hline a \\ b \\ \hline \end{tabular}',
      );
      expect(t.rows, hasLength(2));
      expect(t.linesBelow, hasLength(1));
    });

    test('a position option is accepted', () {
      expect(
        table(r'\begin{tabular}[t]{l} a \end{tabular}').rows,
        hasLength(1),
      );
    });

    test(r'>{…} starts every cell of its column', () {
      final t = table(
        r'\begin{tabular}{>{\bfseries}l<{\,}c} a & b \end{tabular}',
      );
      expect(t.columns.whereType<AlignColumn>(), hasLength(2));
      expect(t.rows.single.cells.first.toString(), contains('textbf'));
      expect(
        toLatex(parseLatex(r'\begin{tabular}{>{\bfseries}l} a \end{tabular}')),
        contains(r'\textbf{a}'),
      );
    });

    test(r'>{$}c<{$} makes a math column', () {
      final t = table(r'\begin{tabular}{>{$}c<{$}l} x^2 & text \end{tabular}');
      expect(t.rows.single.cells.first.toString(), contains('scripts'));
      expect(t.rows.single.cells.last.toString(), contains('textgroup'));
    });

    test('paragraph columns wrap their text', () {
      final narrow = renderLatex(
        r'\begin{tabular}{p{3cm}} the quick brown fox jumps over the lazy dog'
        r' \end{tabular}',
      );
      final wide = renderLatex(
        r'\begin{tabular}{l} the quick brown fox jumps over the lazy dog'
        r' \end{tabular}',
      );
      expect(
        narrow.height + narrow.depth,
        greaterThan(wide.height + wide.depth),
      );
    });
  });

  group('booktabs', () {
    test('rules have their weights and padding', () {
      final t = table(
        r'\begin{tabular}{ll} \toprule a & b \\ \midrule c & d \\'
        r' \cmidrule(lr){1-2} e & f \\ \bottomrule \end{tabular}',
      );
      final top = t.rows[0].linesAbove.single;
      final mid = t.rows[1].linesAbove.single;
      final cmid = t.rows[2].linesAbove.single;
      final bottom = t.linesBelow.single;
      expect(top.thickness, greaterThan(mid.thickness));
      expect(mid.thickness, greaterThan(cmid.thickness));
      expect(bottom.thickness, top.thickness);
      expect((cmid.fromColumn, cmid.toColumn), (1, 2));
      expect(mid.spaceAbove + mid.spaceBelow, greaterThan(0));
    });

    test('a heavier rule is drawn thicker', () {
      double rule(String command) => renderLatex(
        '\\begin{tabular}{l} $command a \\end{tabular}',
      ).items.whereType<RectItem>().first.height;
      expect(rule(r'\toprule'), greaterThan(rule(r'\midrule')));
      expect(rule(r'\midrule'), greaterThan(rule(r'\hline')));
    });

    test(r'\addlinespace adds space and no rule', () {
      final plain = renderLatex(r'\begin{tabular}{l} a \\ b \end{tabular}');
      final spaced = renderLatex(
        r'\begin{tabular}{l} a \\ \addlinespace b \end{tabular}',
      );
      expect(
        spaced.height + spaced.depth,
        greaterThan(plain.height + plain.depth),
      );
      expect(spaced.items.whereType<RectItem>(), isEmpty);
    });
  });

  group('tabularx, tabular*, longtable', () {
    test('X columns share the width and become paragraph columns', () {
      final t = table(r'\begin{tabularx}{10cm}{lX} a & b \end{tabularx}');
      expect(t.environment, 'tabular');
      final x = t.columns.whereType<AlignColumn>().last;
      expect(x.isParagraph, isTrue);
      expect(x.width!.value, 5);
    });

    test('tabular* and longtable read as tabular', () {
      expect(
        table(r'\begin{tabular*}{8cm}{ll} a & b \end{tabular*}').environment,
        'tabular',
      );
      expect(
        table(r'\begin{longtable}{ll} a & b \end{longtable}').environment,
        'tabular',
      );
    });
  });

  group('table float', () {
    test('caption on a line of its own, centering and label ignored', () {
      final r = parseLatex(
        r'\begin{table}[h] \centering \caption{Results}'
        r' \begin{tabular}{cc} a & b \end{tabular} \label{tab:r} \end{table}',
      );
      expect(r.diagnostics, isEmpty);
      final t = r.root.nodes.whereType<ArrayNode>().single;
      expect(t.environment, 'table');
      expect(t.rows, hasLength(2));
      expect(toLatex(r), contains('Results'));
      expect(t.rows.last.cells.single.toString(), contains('tabular'));
    });

    test(r'\caption with a short form', () {
      final r = parseLatex(
        r'\begin{table} \caption[Short]{Long caption} \end{table}',
      );
      expect(r.diagnostics, isEmpty);
      expect(toLatex(r), contains('Long caption'));
      expect(toLatex(r), isNot(contains('Short')));
    });
  });

  group('spanning', () {
    test(r'\multicolumn spans text columns and widens them', () {
      final header = renderLatex(r'\text{Header spanning the table}').width;
      final t = renderLatex(
        r'\begin{tabular}{|c|c|} \hline'
        r' \multicolumn{2}{|c|}{Header spanning the table} \\ \hline'
        r' a & b \\ \hline \end{tabular}',
      );
      expect(t.width, greaterThan(header));
    });

    test(r'\multirow shows its text', () {
      final r = parseLatex(
        r'\begin{tabular}{ll} \multirow{2}{*}{Group} & a \\ & b \end{tabular}',
      );
      expect(r.diagnostics, isEmpty);
      expect(toLatex(r), contains('Group'));
    });
  });

  test('every table round-trips through toLatex to the same layout', () {
    const tables = [
      r'\begin{tabular}{|l|c|r|} \hline a & $x^2$ & c \\ \hline \end{tabular}',
      r'\begin{tabular}{lcr} \toprule A & B & C \\ \midrule 1 & 2 & 3 \\'
          r' \cmidrule{1-2} 4 & 5 & 6 \\ \bottomrule \end{tabular}',
      r'\begin{tabularx}{10cm}{lX} short & long text here \end{tabularx}',
      r'\begin{tabular}{|c|c|} \multicolumn{2}{|c|}{Header} \\ a & b'
          r' \end{tabular}',
      r'\begin{table} \caption{T} \begin{tabular}{cc} a & b \end{tabular}'
          r' \end{table}',
    ];
    for (final tex in tables) {
      final first = renderLatex(tex);
      final again = renderLatex(toLatex(parseLatex(tex)));
      expect(again.width, closeTo(first.width, 1e-6), reason: tex);
      expect(
        again.height + again.depth,
        closeTo(first.height + first.depth, 1e-6),
        reason: tex,
      );
    }
  });

  test('screen readers hear a table, not a matrix', () {
    expect(
      toSpeech(parseLatex(r'\begin{tabular}{ll} A & B \\ C & D \end{tabular}')),
      'table row 1 A B row 2 C D end table',
    );
  });

  test('a bare tabular in text is found as a formula', () {
    final segments = const MathScanner().scan(
      r'See \begin{tabular}{ll} a & b \end{tabular} below.',
    );
    expect(
      segments.whereType<MathSegment>().single.tex,
      startsWith(r'\begin{tabular}'),
    );
  });

  test('every prefix of a table parses while it streams in', () {
    const tex =
        r'\begin{tabular}{|l|c|} \toprule Name & $x^2$ \\ \midrule'
        r' \multicolumn{2}{c}{All} \\ \bottomrule \end{tabular}';
    for (var i = 1; i <= tex.length; i++) {
      expect(
        () => renderLatex(
          tex.substring(0, i),
          parseOptions: const ParseOptions(streaming: true),
        ),
        returnsNormally,
        reason: tex.substring(0, i),
      );
    }
  });

  group('column code and struts', () {
    double lineX(String tex, String word) {
      final l = renderLatex(tex);
      return l.items
          .whereType<TextItem>()
          .firstWhere((t) => t.text.contains(word))
          .x;
    }

    test(r'>{\centering} and >{\raggedleft} set the lines of p columns', () {
      const body = r'{|p{6em}|} ab \end{tabular}';
      final left = lineX(r'\begin{tabular}' + body, 'ab');
      final centre = lineX(
        r'\begin{tabular}{|>{\centering\arraybackslash}p{6em}|} ab'
            r' \end{tabular}',
        'ab',
      );
      final right = lineX(
        r'\begin{tabular}{|>{\raggedleft}p{6em}|} ab \end{tabular}',
        'ab',
      );
      expect(centre, greaterThan(left + 2));
      expect(right, greaterThan(centre + 2));
    });

    test(r'\bigstrut makes a row taller, above and below', () {
      double height(String cell) {
        final l = renderLatex(
          r'\begin{tabular}{c} ' + cell + r' \end{tabular}',
        );
        return l.height + l.depth;
      }

      final plain = height('a');
      expect(height(r'a\bigstrut'), closeTo(plain + 0.4, 0.01));
      expect(height(r'a\bigstrut[t]'), closeTo(plain + 0.2, 0.01));
    });

    test(r'\hdotsfor spaces its dots by its factor', () {
      int dots(String tex) =>
          renderLatex(tex).items.whereType<GlyphItem>().length;
      const row = r'\begin{matrix} a & b & c & d \\ ';
      final normal = dots(row + r'\hdotsfor{4} \end{matrix}');
      final wide = dots(row + r'\hdotsfor[3]{4} \end{matrix}');
      expect(wide, lessThan(normal));
      final r = parseLatex(row + r'\hdotsfor[3]{4} \end{matrix}');
      expect(toLatex(r), contains(r'\hdotsfor[3]{4}'));
      expect(toLatex(parseLatex(toLatex(r))), toLatex(r));
    });
  });

  test(r'\downbracefill and \upbracefill span their cells', () {
    final l = renderLatex(
      r'\begin{tabular}{ccc} a & b & c \\ \multicolumn{3}{c}{\downbracefill}'
      r' \\ \multicolumn{2}{c}{\upbracefill} & \end{tabular}',
    );
    // Built as fontmath.ltx builds them: four pieces and two rules each.
    final pieces = l.items.whereType<PathItem>().toList();
    expect(pieces, hasLength(8));
    expect(l.items.whereType<RectItem>(), hasLength(4));
    final a = l.items.whereType<TextItem>().firstWhere((t) => t.text == 'a');
    final c = l.items.whereType<TextItem>().firstWhere((t) => t.text == 'c');
    final all = [
      ...pieces,
      ...l.items.whereType<RectItem>(),
    ].map(itemBounds).reduce((x, y) => x.union(y));
    expect(all.left, closeTo(a.x, 0.1));
    expect(all.right, closeTo(c.x + c.width, 0.1));
    expect(
      toLatex(parseLatex(r'\begin{tabular}{c} \upbracefill \end{tabular}')),
      contains(r'\upbracefill'),
    );
  });

  test('paragraph columns are justified unless ragged', () {
    const text =
        'The quick brown fox jumps over the lazy dog while the five boxing '
        'wizards jump quickly.';
    // The right edge of each line of words, top to bottom.
    List<double> rightEdges(String spec) {
      final l = renderLatex('\\begin{tabular}{$spec} $text \\end{tabular}');
      final byLine = <int, double>{};
      for (final t in l.items.whereType<TextItem>()) {
        final line = (t.y * 10).round();
        byLine[line] = math.max(byLine[line] ?? 0, t.x + t.width);
      }
      return [for (final k in byLine.keys.toList()..sort()) byLine[k]!];
    }

    final justified = rightEdges('p{9em}');
    expect(justified.length, greaterThan(2));
    for (final r in justified.take(justified.length - 1)) {
      expect(r, closeTo(justified.first, 0.01));
    }
    expect(justified.last, lessThan(justified.first));
    final ragged = rightEdges(r'>{\raggedright}p{9em}');
    expect(ragged.toSet().length, greaterThan(1));
  });

  test('justified paragraphs hyphenate as TeX does', () {
    // TeX's patterns (hyph-en-us): hy-phen-ation, ex-tra-or-di-nary.
    expect(hyphenationPoints('hyphenation'), [2, 6]);
    expect(hyphenationPoints('extraordinary'), [2, 5, 7, 9]);
    expect(hyphenationPoints('table'), [2]); // ta-ble
    expect(hyphenationPoints('math'), isEmpty);
    const text =
        'Hyphenation lets justified paragraphs keep their spacing even when '
        'unusually extraordinary vocabulary appears inconveniently.';
    final l = renderLatex('\\begin{tabular}{p{9em}} $text \\end{tabular}');
    final words = l.items.whereType<TextItem>().map((t) => t.text).toList();
    // A line ends inside a word, with a hyphen.
    expect(words, contains('-'));
    // Ragged columns do not hyphenate.
    final ragged = renderLatex(
      '\\begin{tabular}{>{\\raggedright}p{9em}} $text \\end{tabular}',
    );
    expect(
      ragged.items.whereType<TextItem>().map((t) => t.text),
      isNot(contains('-')),
    );
  });
}
