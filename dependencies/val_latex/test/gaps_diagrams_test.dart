import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

DiagramNode diagram(String tex) {
  final r = parseLatex(tex);
  expect(
    r.diagnostics.where((d) => d.severity == Severity.error),
    isEmpty,
    reason: tex,
  );
  return r.root.nodes.whereType<DiagramNode>().single;
}

ProofTreeNode proof(String tex) {
  final r = parseLatex(tex);
  expect(
    r.diagnostics.where((d) => d.severity == Severity.error),
    isEmpty,
    reason: tex,
  );
  return r.root.nodes.whereType<ProofTreeNode>().single;
}

/// Paths drawn for arrows (labels and objects are glyphs).
List<PathItem> paths(String tex) =>
    renderLatex(tex).items.whereType<PathItem>().toList();

/// The glyphs whose source is [text] in [tex].
List<GlyphItem> glyphsOf(String tex, String text) {
  final at = tex.indexOf(text);
  return [
    for (final g in renderLatex(tex).items.whereType<GlyphItem>())
      if (g.info.span?.start == at) g,
  ];
}

/// The commands' points.
List<(double, double)> points(PathItem p) => [
  for (final c in p.commands)
    switch (c) {
      MoveTo(:final x, :final y) || LineTo(:final x, :final y) => (x, y),
      QuadTo(:final x, :final y) => (x, y),
      CubicTo(:final x, :final y) => (x, y),
      ClosePath() => null,
    },
].nonNulls.toList();

const square =
    r'\begin{tikzcd} A \arrow[r, "f"] \arrow[d, "g"'
    "'"
    r'] & B \arrow[d, "h"] \\ C \arrow[r, "k"'
    "'"
    r', hook] & D \end{tikzcd}';

const samples = [
  square,
  r'\begin{tikzcd} P \arrow[r] \arrow[d] \arrow[dr, phantom, "\lrcorner", very near start] & X \arrow[d, "f"] \\ Y \arrow[r, "g"'
      "'"
      r'] & Z \end{tikzcd}',
  r'\begin{tikzcd}[row sep=large, column sep=2em] X \ar[dr, bend left=20, "u"] \ar[r, two heads, dashed] & Y \ar[d, Rightarrow] \\ & Z \end{tikzcd}',
  r'\begin{tikzcd} A \arrow[r, shift left, "f"] \arrow[r, shift right, "g"'
      "'"
      r'] & B \arrow[r, mapsto, "\phi" description] & C \arrow[r, tail] & D \arrow[r, harpoon] & E \arrow[r, dotted, no head] & F \end{tikzcd}',
  r'\begin{tikzcd}[column sep=small] & A \arrow[dl] \arrow[dr] & \\ B \arrow[rr, crossing over] & & C \\ & D \arrow[uu, crossing over] & \end{tikzcd}',
  r'\begin{tikzcd}[ampersand replacement=\&] A \arrow{r}{f} \& B \rar[swap]{g} \& C \end{tikzcd}',
  r'\begin{prooftree} \AxiomC{$A$} \AxiomC{$B$} \RightLabel{$\wedge$I} \BinaryInfC{$A \wedge B$} \end{prooftree}',
  r'\begin{prooftree} \AxiomC{$[A]^1$} \noLine \UnaryInfC{$\vdots$} \UnaryInfC{$B$} \LeftLabel{1} \RightLabel{$\to$I} \UnaryInfC{$A \to B$} \AxiomC{$A$} \doubleLine \BinaryInfC{$B$} \dashedLine \UnaryInfC{$C$} \dottedLine \UnaryInfC{$D$} \end{prooftree}',
  r'\begin{prooftree} \rootAtTop \AXC{$a$} \AXC{$b$} \AXC{$c$} \TIC{$abc$} \end{prooftree}',
  r'\begin{prooftree} \Axiom$A \fCenter \vdash B$ \UnaryInf$A \fCenter \vdash B \lor C$ \end{prooftree}',
];

void main() {
  group('tikzcd: parsing', () {
    test('cells and arrows', () {
      final d = diagram(square);
      expect(d.rows, hasLength(2));
      expect(d.rows.every((r) => r.length == 2), isTrue);
      expect(d.arrows, hasLength(4));
      final [f, g, h, k] = d.arrows;
      expect((f.fromRow, f.fromColumn, f.toRow, f.toColumn), (0, 0, 0, 1));
      expect((g.toRow, g.toColumn), (1, 0));
      expect((h.fromRow, h.fromColumn, h.toRow, h.toColumn), (0, 1, 1, 1));
      expect(g.labels.single.swap, isTrue);
      expect(f.labels.single.swap, isFalse);
      expect(k.tail, DiagramTip.hook);
      expect(k.head, DiagramTip.arrow);
      expect(f.labels.single.body.dump(), '(row (sym text="f" atom="ord"))');
    });

    test('directions repeat: rr, dl, uu', () {
      final d = diagram(
        r'\begin{tikzcd} A \arrow[rr] \arrow[dr] & & B \\ & C \arrow[ul] \end{tikzcd}',
      );
      expect(
        [for (final a in d.arrows) (a.rowOffset, a.columnOffset)],
        [(0, 2), (1, 1), (-1, -1)],
      );
    });

    test('the old forms and the shortcuts', () {
      final d = diagram(
        r'\begin{tikzcd} A \arrow{r}{f} \arrow[dashed]{d}[swap]{g} & B \rar{h} & C \\ D \end{tikzcd}',
      );
      final [f, g, h] = d.arrows;
      expect(f.columnOffset, 1);
      expect(f.labels.single.swap, isFalse);
      expect(g.rowOffset, 1);
      expect(g.line, DiagramLine.dashed);
      expect(g.labels.single.swap, isTrue);
      expect((h.fromColumn, h.toColumn), (1, 2));
      expect(h.labels, hasLength(1));
    });

    test('to= and from= name cells', () {
      final d = diagram(
        r'\begin{tikzcd} A \arrow[to=2-2] & B \\ C & D \arrow[from=1-2, to=2-1] \end{tikzcd}',
      );
      expect((d.arrows[0].toRow, d.arrows[0].toColumn), (1, 1));
      final b = d.arrows[1];
      expect((b.fromRow, b.fromColumn, b.toRow, b.toColumn), (0, 1, 1, 0));
    });

    test('arrow styles', () {
      DiagramArrow one(String options) => diagram(
        '\\begin{tikzcd} A \\arrow[r, $options] & B \\end{tikzcd}',
      ).arrows.single;
      expect(one('<-').tail, DiagramTip.arrow);
      expect(one('<-').head, DiagramTip.none);
      expect(one('<->').head, DiagramTip.arrow);
      expect(one('-').head, DiagramTip.none);
      expect(one('two heads').head, DiagramTip.twoHeads);
      expect(one("hook'").tail, DiagramTip.hookOpposite);
      expect(one('tail').tail, DiagramTip.tail);
      expect(one('mapsto').tail, DiagramTip.bar);
      expect(one('Rightarrow').doubleLine, isTrue);
      expect(one('Leftarrow').tail, DiagramTip.arrow);
      expect(one('equal').doubleLine, isTrue);
      expect(one('equal').head, DiagramTip.none);
      expect(one('dashed').line, DiagramLine.dashed);
      expect(one('dotted').line, DiagramLine.dotted);
      expect(one('bend left').bend, 30);
      expect(one('bend right=45').bend, -45);
      expect(one('shift left').shift, const Dimension(0.56, LengthUnit.ex));
      expect(one('shift right=2').shift, const Dimension(-1.12, LengthUnit.ex));
      expect(one('shift left=3pt').shift, const Dimension(3, LengthUnit.pt));
      expect(one('phantom').drawn, isFalse);
      expect(one('crossing over').crossingOver, isTrue);
      expect(one('red').color, isNotNull);
      // A later style keeps what it does not name (as TikZ does).
      expect(one('Rightarrow, rightarrow').doubleLine, isTrue);
      expect(one('hook, two heads').tail, DiagramTip.hook);
    });

    test('label options', () {
      final labels = diagram(
        r'\begin{tikzcd} A \arrow[r, "a" near start, "b"'
        "'"
        r' description, "c"{very near end, swap}, "{x, y}"] & B \end{tikzcd}',
      ).arrows.single.labels;
      expect(labels.map((l) => l.position), [0.25, 0.5, 0.875, 0.5]);
      expect(labels.map((l) => l.swap), [false, true, true, false]);
      expect(labels[1].placement, DiagramLabelPlacement.description);
      expect(labels[3].body.dump(), contains('(sym text=","'));
      // Position keys on the arrow apply to its labels; phantom labels
      // are centred.
      final corner = diagram(
        r'\begin{tikzcd} A \arrow[dr, phantom, "\lrcorner", very near start] & B \\ C & D \end{tikzcd}',
      ).arrows.single.labels.single;
      expect(corner.position, 0.125);
      expect(corner.placement, DiagramLabelPlacement.center);
    });

    test('environment options', () {
      final d = diagram(
        r'\begin{tikzcd}[row sep=large, column sep={3em,between origins}, arrows=dashed] A \arrow[r] & B \end{tikzcd}',
      );
      expect(d.rowSep, const Dimension(2.7, LengthUnit.em));
      expect(d.columnSep, const Dimension(3, LengthUnit.em));
      expect(d.columnSepBetweenOrigins, isTrue);
      expect(d.arrows.single.line, DiagramLine.dashed);
      expect(
        diagram(
          r'\begin{tikzcd}[ampersand replacement=\&] A \arrow[r] \& B \end{tikzcd}',
        ).rows.single,
        hasLength(2),
      );
    });

    test(r'\arrow means nothing outside a diagram', () {
      expect(parseLatex(r'A \arrow[r] B').hasErrors, isTrue);
      expect(parseLatex(r'\AxiomC{A}').hasErrors, isTrue);
    });
  });

  group('tikzcd: layout', () {
    test('labels sit on the left of an arrow, or the right when swapped', () {
      final f = glyphsOf(square, 'f"').single;
      final k = glyphsOf(square, "k\"'").single;
      final a = glyphsOf(square, 'A').single;
      final c = glyphsOf(square, 'C').single;
      expect(f.y, lessThan(a.y), reason: 'f above the A→B arrow');
      expect(k.y, greaterThan(c.y), reason: 'k below the C→D arrow');
      final g = glyphsOf(square, "g\"'").single;
      expect(g.x, lessThan(a.x + 0.3), reason: 'g left of the A→C arrow');
      final h = glyphsOf(square, 'h"').single;
      final b = glyphsOf(square, 'B').single;
      expect(h.x, greaterThan(b.x), reason: 'h right of the B→D arrow');
      // Labels are in script style.
      expect(f.size, lessThan(a.size));
    });

    test('arrows are paths between the objects, with heads', () {
      final items = paths(r'\begin{tikzcd} A \arrow[r] & B \end{tikzcd}');
      expect(items, hasLength(2)); // the line and its head
      final line = points(items.first);
      final a = glyphsOf(r'\begin{tikzcd} A \arrow[r] & B \end{tikzcd}', 'A');
      expect(line.first.$1, greaterThan(a.single.x + 0.6));
      // Horizontal, on the math axis.
      expect(line.first.$2, closeTo(line.last.$2, 1e-9));
      expect(line.first.$2, closeTo(-0.25, 0.01));
    });

    test('a one-row diagram sits on the baseline', () {
      final row = renderLatex(r'\begin{tikzcd} A \arrow[r] & B \end{tikzcd}');
      expect(row.depth, lessThan(0.4));
      final square2 = renderLatex(square);
      expect(square2.height - square2.depth, lessThan(0.3));
    });

    test('row and column separations', () {
      double h(String sep) {
        final l = renderLatex(
          '\\begin{tikzcd}[row sep=$sep] A \\arrow[d] \\\\ B \\end{tikzcd}',
        );
        return l.height + l.depth;
      }

      expect(h('large'), closeTo(h('small') + 1.8, 1e-6));
      double w(String sep) => renderLatex(
        '\\begin{tikzcd}[column sep=$sep] A \\arrow[r] & B \\end{tikzcd}',
      ).width;
      expect(w('huge') - w('tiny'), closeTo(4.2, 1e-6));
    });

    test('double, dashed and bent lines', () {
      const double = r'\begin{tikzcd} A \arrow[r, Rightarrow] & B \end{tikzcd}';
      expect(paths(double), hasLength(3)); // two lines and a head
      final dashed = paths(
        r'\begin{tikzcd} A \arrow[r, dashed] & B \end{tikzcd}',
      ).first;
      expect(dashed.commands.whereType<MoveTo>().length, greaterThan(3));
      final bent = points(
        paths(r'\begin{tikzcd} A \arrow[r, bend left] & B \end{tikzcd}').first,
      );
      final top = bent.map((p) => p.$2).reduce((a, b) => a < b ? a : b);
      expect(top, lessThan(bent.first.$2 - 0.2), reason: 'bulges upwards');
      final phantom = paths(
        r'\begin{tikzcd} A \arrow[r, phantom, "\subset"] & B \end{tikzcd}',
      );
      expect(phantom, isEmpty);
    });

    test('a description label breaks its arrow', () {
      final items = paths(
        r'\begin{tikzcd}[column sep=large] A \arrow[r, "f" description] & B \end{tikzcd}',
      );
      expect(items, hasLength(3)); // two pieces of line and a head
    });

    test('crossing over breaks the arrows drawn before it', () {
      const plain =
          r'\begin{tikzcd} & A \arrow[d] & \\ B \arrow[rr] & {} & C \\ & D & \end{tikzcd}';
      const crossing =
          r'\begin{tikzcd} & A \arrow[dd] & \\ B \arrow[rr, crossing over] & & C \\ & D & \end{tikzcd}';
      expect(paths(crossing), hasLength(5)); // A→D in two pieces
      expect(paths(plain), hasLength(4));
    });

    test('arrows to cells outside the grid are not drawn', () {
      expect(paths(r'\begin{tikzcd} A \arrow[rrr] & B \end{tikzcd}'), isEmpty);
    });
  });

  group('prooftree', () {
    test('a stack of inferences', () {
      final p = proof(samples[7]);
      expect(p.roots, hasLength(1));
      final d = p.roots.single;
      expect(d.command, r'\UnaryInfC');
      expect(d.ruleStyle, DiagramLine.dotted);
      final c = d.premises.single;
      expect(c.ruleStyle, DiagramLine.dashed);
      final b = c.premises.single;
      expect(b.rule, ProofRule.double);
      expect(b.premises, hasLength(2));
      final impl = b.premises.first;
      expect(impl.leftLabel, isNotNull);
      expect(impl.rightLabel, isNotNull);
      expect(impl.premises.single.premises.single.rule, ProofRule.none);
      expect(b.premises.last.isAxiom, isTrue);
    });

    test(r'\always… lines last; the others apply once', () {
      final p = proof(
        r'\begin{prooftree} \alwaysDoubleLine \AxiomC{a} \UnaryInfC{b} \singleLine \UnaryInfC{c} \UnaryInfC{d} \end{prooftree}',
      );
      final d = p.roots.single;
      expect(d.rule, ProofRule.double);
      expect(d.premises.single.rule, ProofRule.single);
      expect(d.premises.single.premises.single.rule, ProofRule.double);
    });

    test(r'the $…\fCenter…$ forms are math', () {
      final s = proof(samples[9]).roots.single;
      expect(s.isMath, isTrue);
      expect(s.beforeCenter!.dump(), '(row (sym text="A" atom="ord"))');
      expect(s.conclusion.dump(), contains('vdash'));
    });

    test(r'a user \fCenter ends the left part', () {
      final s = proof(
        r'\def\fCenter{\vdash} \begin{prooftree} \Axiom$A \fCenter B$ \end{prooftree}',
      ).roots.single;
      expect(s.beforeCenter!.dump(), contains('vdash'));
      expect(s.conclusion.dump(), isNot(contains('vdash')));
    });

    test('missing premises are a warning, not an error', () {
      final r = parseLatex(
        r'\begin{prooftree} \AxiomC{a} \BinaryInfC{b} \end{prooftree}',
      );
      expect(r.hasErrors, isFalse);
      expect(r.diagnostics.single.code, 'proofStackUnderflow');
      final tree = r.root.nodes.single as ProofTreeNode;
      expect(tree.roots.single.premises, hasLength(1));
    });

    test('layout: the conclusion under its premises, the line between', () {
      const tex =
          r'\begin{prooftree} \AxiomC{$A$} \AxiomC{$B$} \BinaryInfC{$C$} \end{prooftree}';
      final a = glyphsOf(tex, r'A$').single;
      final b = glyphsOf(tex, r'B$').single;
      final c = glyphsOf(tex, r'C$').single;
      expect(c.y, greaterThan(a.y + 1));
      expect(a.y, closeTo(b.y, 1e-9));
      expect(c.x, greaterThan(a.x));
      expect(c.x, lessThan(b.x));
      final rule = renderLatex(tex).items.whereType<RectItem>().single;
      expect(rule.y, greaterThan(a.y));
      expect(rule.y, lessThan(c.y - 0.6));
      // .2in between the premises, 4pt of overhang.
      expect(rule.width, greaterThan(b.x - a.x + 1.4));
      // The baseline is the conclusion's.
      expect(c.y, closeTo(0, 1e-9));
    });

    test('layout: double, none, dashed lines and labels', () {
      List<DisplayItem> items(String tex) => renderLatex(tex).items;
      const base = r'\begin{prooftree} \AxiomC{$A$} ';
      expect(
        items(
          '$base\\doubleLine \\UnaryInfC{\$B\$} \\end{prooftree}',
        ).whereType<RectItem>(),
        hasLength(2),
      );
      expect(
        items(
          '$base\\noLine \\UnaryInfC{\$B\$} \\end{prooftree}',
        ).whereType<RectItem>(),
        isEmpty,
      );
      expect(
        items(
          '$base\\dashedLine \\UnaryInfC{\$B\$} \\end{prooftree}',
        ).whereType<PathItem>(),
        hasLength(1),
      );
      const labelled =
          '$base\\RightLabel{R} \\LeftLabel{L} \\UnaryInfC{\$B\$} \\end{prooftree}';
      final rule = items(labelled).whereType<RectItem>().single;
      final texts = renderLatex(labelled).items.whereType<TextItem>().toList();
      final glyphs = renderLatex(labelled).items.whereType<GlyphItem>();
      final xs = [...texts.map((t) => t.x), ...glyphs.map((g) => g.x)];
      expect(xs.any((x) => x > rule.x + rule.width), isTrue);
      expect(xs.any((x) => x < rule.x), isTrue);
    });

    test(r'\rootAtTop puts the conclusion above', () {
      final c = glyphsOf(samples[8], 'abc').first;
      final a = glyphsOf(samples[8], r'a$').single;
      expect(c.y, lessThan(a.y));
    });
  });

  group('outputs', () {
    test('toLatex gives back the same tree', () {
      for (final tex in samples) {
        final r = parseLatex(tex);
        final back = toLatex(r);
        final again = parseLatex(back);
        expect(again.hasErrors, isFalse, reason: back);
        expect(renderLatex(back).width, closeTo(renderLatex(tex).width, 1e-6));
        expect(
          renderLatex(back).height,
          closeTo(renderLatex(tex).height, 1e-6),
        );
      }
      expect(
        parseLatex(toLatex(parseLatex(square))).root.dump(),
        parseLatex(square).root.dump(),
      );
    });

    test('speech describes the diagram', () {
      expect(
        toSpeech(parseLatex(square)),
        'commutative diagram with 4 objects and 4 arrows '
        'from A to B labelled f from A to C labelled g '
        'from B to D labelled h from C to D labelled k end diagram',
      );
      expect(
        toSpeech(parseLatex(samples[6])),
        'proof tree from A and B infer A and B by and I end proof tree',
      );
      expect(
        toSpeech(parseLatex(square), language: SpeechLanguage.french),
        startsWith('diagramme commutatif avec 4 objets et 4 flèches'),
      );
    });

    test('every prefix parses, lays out and is written back', () {
      for (final tex in samples) {
        for (var i = 0; i <= tex.length; i++) {
          final part = tex.substring(0, i);
          for (final streaming in [true, false]) {
            final options = ParseOptions(streaming: streaming);
            final r = parseLatex(part, options: options);
            renderLatex(part, parseOptions: options);
            toLatex(r);
            toSpeech(r);
          }
        }
      }
    });

    test('odd input renders something', () {
      for (final tex in [
        r'\begin{tikzcd}\end{tikzcd}',
        r'\begin{tikzcd} A \arrow[r, "unclosed] & B \end{tikzcd}',
        r'\begin{tikzcd} A \arrow[r, to=x-y, from=foo] & B \end{tikzcd}',
        r'\begin{tikzcd} A \arrow[r, bend left=x, shift left=y] & B \end{tikzcd}',
        r'\begin{tikzcd} {A \arrow[r]} & B \\ \begin{tikzcd} C \arrow[r] & D \end{tikzcd} \end{tikzcd}',
        r'\begin{tikzcd} A \arrow[] \arrow[r, "" ] & B \end{tikzcd}',
        r'\begin{prooftree}\end{prooftree}',
        r'\begin{prooftree} x & y \\ \UnaryInfC{a} \AxiomC{b} \AxiomC{c} \end{prooftree}',
        r'\begin{prooftree} \Axiom$a$ \UnaryInf{b} \end{prooftree}',
        r'\begin{prooftree} \AxiomC{a} \kernHyps{1em} \insertBetweenHyps{x} \DisplayProof \end{prooftree}',
      ]) {
        final r = parseLatex(tex);
        final l = renderLatex(tex);
        expect(l.width, isNonNegative, reason: tex);
        toLatex(r);
        toSpeech(r);
      }
    });
  });
}
