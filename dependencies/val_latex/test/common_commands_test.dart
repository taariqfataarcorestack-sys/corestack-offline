import 'package:test/test.dart';
import 'package:val_latex/advanced.dart' show textSymbols;
import 'package:val_latex/val_latex.dart';

void clean(String tex) {
  final r = parseLatex(tex);
  expect(r.diagnostics, isEmpty, reason: tex);
}

/// The layout of [tex] and of its toLatex output agree.
void roundTrips(String tex) {
  final first = renderLatex(tex);
  final again = renderLatex(toLatex(parseLatex(tex)));
  expect(again.width, closeTo(first.width, 1e-6), reason: tex);
  expect(
    again.height + again.depth,
    closeTo(first.height + first.depth, 1e-6),
    reason: tex,
  );
}

ArrayNode array(String tex) =>
    parseLatex(tex).root.nodes.whereType<ArrayNode>().single;

String text(MathNode cell) {
  final b = StringBuffer();
  void walk(MathNode n) {
    if (n is TextNode) b.write(n.text);
    for (final (_, child) in n.slots) {
      if (child != null) walk(child);
    }
  }

  walk(cell);
  return b.toString();
}

void main() {
  group('common package commands, without loading the package', () {
    test('physics shortcuts that clash with nothing', () {
      for (final tex in [
        r'\abs{x} + \norm{v}',
        r'\dv{f}{x} = \pdv{g}{x}{y}',
        r'\int f \dd x',
        r'\Tr A + \rank M + \erf(x)',
        r'\expval{H} \ketbra{a}{b}',
        r'\diff{y}{x}',
      ]) {
        clean(tex);
      }
      expect(parseLatex(r'\abs{x}').dump(), contains('leftright'));
    });

    test('names physics redefines keep their LaTeX meaning', () {
      expect(parseLatex(r'\div').dump(), contains('÷'));
      expect(parseLatex(r'\Re').dump(), contains('ℜ'));
    });

    test('a user definition wins, without a warning', () {
      final r = parseLatex(r'\newcommand{\abs}[1]{|#1|} \abs{x}');
      expect(r.diagnostics, isEmpty);
      expect(r.dump(), isNot(contains('leftright')));
      final m = parseLatex(
        r'\abs{x}',
        options: const ParseOptions(macros: {r'\abs': '[#1]'}),
      );
      expect(m.diagnostics, isEmpty);
    });

    test('operator names, as their packages define them', () {
      for (final (tex, text) in [
        (r'\sgn', 'sgn'),
        (r'\Var', 'Var'),
        (r'\lcm', 'lcm'),
        (r'\Span', 'span'),
        (r'\arcsinh', 'arcsinh'),
        (r'\arccot', 'arccot'),
        (r'\asin', 'asin'),
        (r'\sech', 'sech'),
        (r'\trace', 'tr'),
        (r'\Trace', 'Tr'),
      ]) {
        final r = parseLatex('$tex x');
        expect(r.diagnostics, isEmpty, reason: tex);
        expect(toLatex(r), contains('{$text}'), reason: tex);
      }
      // randexam: \DeclareMathOperator{\Corr}{\rho}.
      expect(parseLatex(r'\Corr').dump(), contains('ρ'));
      expect(toLatex(parseLatex(r'5\percent')), r'5\%');
    });

    test('fractions, vectors, arcs, symbols, fonts', () {
      for (final tex in [
        r'\sfrac{1}{2} \nicefrac{3}{4}',
        r'\vv{AB} \wideparen{AB} \overarc{AB}',
        r'25\celsius',
        r'\lBrack a \rBrack \qed',
        r'\mathbbm{1} \mathds{1}',
      ]) {
        clean(tex);
        roundTrips(tex);
      }
    });

    test('the catalog lists them', () {
      expect(
        LatexCatalog.instance.allCommands,
        containsAll([r'\abs', r'\sfrac', r'\vv', r'\celsius']),
      );
    });
  });

  group('text commands and spacing', () {
    test(r'\textsuperscript and \textsubscript, in text and in math', () {
      clean(r'\text{1\textsuperscript{st}, H\textsubscript{2}O}');
      clean(r'x\textsuperscript{2}');
      final plain = renderLatex(r'\text{1st}');
      final raised = renderLatex(r'\text{1\textsuperscript{st}}');
      expect(raised.height, greaterThan(plain.height));
    });

    test(r'\textsl and \slshape are accepted', () {
      clean(r'\textsl{slanted} \text{\slshape s}');
    });

    test(r'\vspace adds space after its line, negative pulls closer', () {
      double h(String tex) {
        final l = renderLatex(tex);
        return l.height + l.depth;
      }

      expect(h(r'a\vspace{2em}'), closeTo(h('a') + 2, 1e-9));
      expect(h(r'a\vspace{1em} \\ b'), closeTo(h(r'a \\ b') + 1, 1e-9));
      expect(
        h(r'\begin{aligned} a \vspace{-0.5em} \\ b \end{aligned}'),
        closeTo(h(r'\begin{aligned} a \\ b \end{aligned}') - 0.5, 1e-9),
      );
      expect(toLatex(parseLatex(r'a\vspace{1em}')), r'a\vspace{1em}');
    });

    test(r'\hfill is a space', () {
      expect(
        renderLatex(r'a\hfill b').width,
        greaterThan(renderLatex('ab').width),
      );
    });
  });

  group('lists', () {
    test('itemize marks each item', () {
      final a = array(
        r'\begin{itemize} \item One $x^2$ \item Two \end{itemize}',
      );
      expect(a.environment, 'itemize');
      expect(a.rows, hasLength(2));
      expect(text(a.rows[0].cells[0]), '•');
      expect(text(a.rows[1].cells[1]), 'Two');
    });

    test('enumerate numbers, nested lists by letter', () {
      final a = array(
        r'\begin{enumerate} \item a \begin{enumerate} \item b \end{enumerate}'
        r' \item c \end{enumerate}',
      );
      expect(text(a.rows[0].cells[0]), '1.');
      // The nested list is a row of its own, under its item.
      final nested = (a.rows[1].cells[1] as RowNode).nodes.single;
      expect(text(nested), contains('(a)'));
      expect(text(a.rows[2].cells[0]), '2.');
    });

    test(r'\item[label] and description', () {
      final a = array(
        r'\begin{description} \item[Mass] how much \end{description}',
      );
      expect(text(a.rows.single.cells.first), 'Mass');
      final b = array(r'\begin{itemize} \item[$\star$] x \end{itemize}');
      expect(
        parseLatex(r'\begin{itemize} \item[$\star$] x \end{itemize}').dump(),
        contains('⋆'),
      );
      expect(b.rows, hasLength(1));
    });

    test('round trips through toLatex', () {
      for (final tex in [
        r'\begin{itemize} \item One \item Two \end{itemize}',
        r'\begin{enumerate} \item a \begin{itemize} \item b \end{itemize}'
            r' after \item[x)] c \end{enumerate}',
        r'\begin{description} \item[A] one \item[] two \end{description}',
      ]) {
        clean(tex);
        roundTrips(tex);
        expect(toLatex(parseLatex(tex)), isNot(contains(r'\text')));
      }
    });

    test('a nested list starts on its item\'s line', () {
      double y(MathLayout l, String text) =>
          l.items.whereType<TextItem>().firstWhere((t) => t.text == text).y;
      final l = renderLatex(
        r'\begin{itemize}\item \begin{enumerate}\item a \item b \item c'
        r'\end{enumerate}\item d\end{itemize}',
      );
      expect(y(l, '•'), closeTo(y(l, 'a'), 1e-9));
      expect(y(l, 'd'), greaterThan(y(l, 'c')));
      // With words first, the list goes under them.
      final words = renderLatex(
        r'\begin{itemize}\item x \begin{enumerate}\item a\end{enumerate}'
        r'\end{itemize}',
      );
      expect(y(words, 'a'), greaterThan(y(words, 'x')));
    });

    test('screen readers hear a list, not a matrix', () {
      expect(
        toSpeech(parseLatex(r'\begin{itemize} \item a \item b \end{itemize}')),
        'list item a item b end list',
      );
      expect(
        toSpeech(parseLatex(r'\begin{enumerate} \item a \end{enumerate}')),
        'list 1. a end list',
      );
      expect(toSpeech(parseLatex(r'25\celsius')), contains('degrees C'));
    });

    test('given a width, long items wrap', () {
      const tex =
          r'\begin{enumerate} \item The quick brown fox jumps over the lazy'
          r' dog while $x^2 + y^2 = z^2$ holds. \begin{itemize} \item A'
          r' nested item long enough to need a second line. \end{itemize}'
          r' \end{enumerate}';
      final natural = renderLatex(tex).width;
      expect(natural, greaterThan(20));
      final wrapped = renderLatex(
        tex,
        layoutOptions: const LayoutOptions(displayMode: true, maxWidth: 20),
      );
      expect(wrapped.width, lessThanOrEqualTo(20 + 1e-9));
      final prepared = prepareFormula(
        parseLatex(tex),
        options: const LayoutOptions(displayMode: true),
      ).layoutAt(20);
      expect(prepared.width, lessThanOrEqualTo(20 + 1e-9));
      expect(prepared.height + prepared.depth, greaterThan(2.4));
    });

    test('a bare list in text is found as a formula', () {
      final segments = const MathScanner().scan(
        r'Steps: \begin{enumerate} \item a \end{enumerate} done.',
      );
      expect(
        segments.whereType<MathSegment>().single.tex,
        startsWith(r'\begin{enumerate}'),
      );
    });

    test('every prefix parses while it streams in', () {
      const tex =
          r'\begin{enumerate} \item[a] $x^2$ \item b \begin{itemize}'
          r' \item c \end{itemize} \end{enumerate}';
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
  });

  group('amsmath and mathtools', () {
    test(r'\intertext is a line across the alignment', () {
      const tex =
          r'\begin{align} a &= b \\ \intertext{and therefore} c &= d'
          r' \end{align}';
      clean(tex);
      final a = array(tex);
      expect(a.rows, hasLength(3));
      expect(a.rows[1].numbered, isFalse);
      roundTrips(tex);
      // The text does not widen the columns: the rows keep their width.
      final long = renderLatex(
        r'\begin{aligned} a &= b \\ \intertext{a much longer line of text}'
        r' c &= d \end{aligned}',
      );
      final short = renderLatex(
        r'\begin{aligned} a &= b \\ c &= d \end{aligned}',
      );
      expect(long.width, greaterThan(short.width));
      expect(renderLatex(r'\shortintertext{x}').width, greaterThan(0));
    });

    test('cases* has a text condition column', () {
      const tex = r'\begin{cases*} 1 & if $x>0$ \\ 0 & otherwise \end{cases*}';
      clean(tex);
      final cell = array(tex).rows[1].cells[1] as RowNode;
      expect(cell.nodes.single, isA<TextGroupNode>());
      expect(text(cell), 'otherwise');
      roundTrips(tex);
      for (final name in ['dcases*', 'rcases*', 'drcases*']) {
        clean('\\begin{$name} a & b \\end{$name}');
      }
    });

    test('subequations holds its equations', () {
      const tex =
          r'\begin{subequations} \begin{align} a&=b \\ c&=d \end{align}'
          r' \end{subequations}';
      clean(tex);
      roundTrips(tex);
    });
  });

  group('textcomp', () {
    test('every TS1 symbol is defined', () {
      for (final c in [
        r'\textborn',
        r'\texttwelveudash',
        r'\textthreequartersemdash',
        r'\textquotestraightbase',
        r'\textquotestraightdblbase',
      ]) {
        clean('\\text{a$c b}');
      }
    });

    test('straight quotes stay straight, and are written so', () {
      final r = parseLatex(r'\text{\textquotesingle a\textasciigrave}');
      expect(r.dump(), contains("text=\"'a`\""));
      expect(toLatex(r), r'\text{\textquotesingle a\textasciigrave }');
      expect(toLatex(parseLatex(toLatex(r))), toLatex(r));
      // Typed quotes are still TeX's ligatures.
      expect(parseLatex("\\text{``a''}").dump(), contains('“a”'));
      // No placeholder is left anywhere.
      for (final name in textSymbols.keys) {
        final l = renderLatex('\\text{$name}');
        for (final t in l.items.whereType<TextItem>()) {
          expect(t.text, isNot(contains('﷐')), reason: name);
          expect(t.text, isNot(contains('﷑')), reason: name);
        }
      }
    });
  });

  group('KaTeX and flutter_math_fork names', () {
    test('Khan Academy colours colour their argument', () {
      final ka = [
        for (final c in ['blue', 'teal', 'green', 'gold', 'red', 'maroon'])
          for (final l in 'ABCDE'.split('')) '\\$c$l',
        for (final l in 'ABCDE'.split('')) '\\purple$l',
        for (final l in 'ABC'.split('')) '\\mint$l',
        for (final l in 'ABCDEFGHI'.split('')) '\\gray$l',
        r'\blue',
        r'\orange',
        r'\pink',
        r'\red',
        r'\green',
        r'\purple',
        r'\gray',
        r'\kaBlue',
        r'\kaGreen',
      ];
      expect(ka, hasLength(56));
      for (final c in ka) {
        clean('$c{x}+y');
      }
      final blue = renderLatex(r'\blue{x}+y').items.whereType<GlyphItem>();
      expect(blue.first.color, const LatexColor(0xFF6495ED));
      expect(blue.last.color, isNot(blue.first.color));
      expect(
        renderLatex(r'\gray{x}').items.whereType<GlyphItem>().single.color,
        renderLatex(
          r'\textcolor{gray}{x}',
        ).items.whereType<GlyphItem>().single.color,
      );
    });

    test(r'texvc names and \varvdots', () {
      for (final (alias, name) in [
        (r'\bull', r'\bullet'),
        (r'\sub', r'\subset'),
        (r'\sube', r'\subseteq'),
        (r'\supe', r'\supseteq'),
        (r'\varvdots', r'\vdots'),
      ]) {
        clean('a $alias b');
        expect(
          renderLatex('a $alias b').width,
          closeTo(renderLatex('a $name b').width, 1e-9),
          reason: alias,
        );
      }
    });

    test(r"\tmspace is amsmath's spacing helper", () {
      clean(r'a\tmspace+\thinmuskip{.1667em}b');
      clean(r'\text{a\tmspace-{3mu}{.1667em}b}');
      for (final (tm, short) in [
        (r'a\tmspace+{3mu}{.1667em}b', r'a\,b'),
        (r'a\tmspace+\medmuskip{.2222em}b', r'a\:b'),
        (r'a\tmspace-{3mu}{.1667em}b', r'a\!b'),
        (r'\text{a\tmspace+{3mu}{.1667em}b}', r'\text{a\,b}'),
      ]) {
        expect(
          renderLatex(tm).width,
          closeTo(renderLatex(short).width, 1e-3),
          reason: tm,
        );
        roundTrips(tm);
      }
    });
  });

  group(r'\reflectbox and \mathreflectbox', () {
    test('parse: text and math arguments', () {
      clean(r'\reflectbox{R} \mathreflectbox{x^2} \text{a \reflectbox{b} c}');
      final text = parseLatex(r'\reflectbox{R}').root.nodes.single;
      expect(text, isA<ReflectNode>());
      expect((text as ReflectNode).body, isA<TextGroupNode>());
      final math = parseLatex(r'\mathreflectbox{x^2}').root.nodes.single;
      expect((math as ReflectNode).command, r'\mathreflectbox');
      expect(math.body, isNot(isA<TextGroupNode>()));
    });

    test('the content is mirrored in the same space', () {
      final plain = renderLatex(r'\mathrm{F}\,x');
      final mirrored = renderLatex(r'\mathreflectbox{\mathrm{F}\,x}');
      expect(mirrored.width, closeTo(plain.width, 1e-9));
      final a = plain.items.whereType<GlyphItem>().toList();
      final b = mirrored.items.whereType<GlyphItem>().toList();
      expect(b.map((g) => g.glyph), a.map((g) => g.glyph));
      expect(b.every((g) => g.flipped), isTrue);
      // F, at the left, is now at the right.
      expect(
        b.first.x,
        closeTo(plain.width - a.first.x - a.first.advance, 1e-9),
      );
      // Twice is the original.
      final twice = renderLatex(
        r'\mathreflectbox{\mathreflectbox{\mathrm{F}\,x}}',
      ).items.whereType<GlyphItem>();
      expect(twice.every((g) => !g.flipped), isTrue);
      expect(twice.first.x, closeTo(a.first.x, 1e-9));
    });

    test('rules and text runs are mirrored too', () {
      final l = renderLatex(r'\reflectbox{ab}');
      expect(l.items.whereType<TextItem>().single.reflected, isTrue);
      final frac = renderLatex(r'\mathreflectbox{\frac{a}{bcd}}');
      expect(frac.items.whereType<RectItem>(), isNotEmpty);
    });

    test('toLatex writes them back', () {
      for (final f in [
        r'\reflectbox{R}',
        r'\mathreflectbox{x^{2}}',
        r'\text{a \reflectbox{b} c}',
      ]) {
        expect(toLatex(parseLatex(f)), f);
        roundTrips(f);
      }
    });
  });
}
