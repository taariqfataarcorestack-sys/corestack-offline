import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

/// The single top-level node of [input].
MathNode one(String input) {
  final r = parseLatex(input);
  expect(r.hasErrors, isFalse, reason: r.diagnostics.join('\n'));
  expect(r.root.nodes, hasLength(1), reason: r.dump());
  return r.root.nodes.single;
}

List<MathNode> nodes(String input) {
  final r = parseLatex(input);
  expect(r.hasErrors, isFalse, reason: r.diagnostics.join('\n'));
  return r.root.nodes;
}

String dump(String input) => parseLatex(input).dump();

void main() {
  group('symbols', () {
    test('letters, digits and operators get TeX atom classes', () {
      final n = nodes('a+1=b,').cast<SymbolNode>();
      expect(n.map((s) => s.atom), [
        AtomType.ord,
        AtomType.bin,
        AtomType.ord,
        AtomType.rel,
        AtomType.ord,
        AtomType.punct,
      ]);
    });

    test('minus and asterisk are typeset as math symbols', () {
      expect((nodes('a-b').last as SymbolNode).text, 'b');
      expect((nodes('a-b')[1] as SymbolNode).text, '−');
      expect((nodes('a*b')[1] as SymbolNode).text, '∗');
    });

    test('commands map to Unicode', () {
      final s = one(r'\alpha') as SymbolNode;
      expect(s.text, 'α');
      expect(s.command, r'\alpha');
      expect((one(r'\leq') as SymbolNode).atom, AtomType.rel);
      expect((one(r'\varnothing') as SymbolNode).variant, isTrue);
    });

    test('Unicode math characters get the right class', () {
      expect((one('≤') as SymbolNode).atom, AtomType.rel);
      expect((one('×') as SymbolNode).atom, AtomType.bin);
      expect(one('∑'), isA<OpNode>());
    });

    test('Arabic letters and digits are ordinary symbols without warnings', () {
      final r = parseLatex('س + ٣');
      expect(r.diagnostics, isEmpty);
      expect((r.root.nodes.first as SymbolNode).text, 'س');
      expect((r.root.nodes.last as SymbolNode).text, '٣');
    });

    test('a combining accent on a math letter becomes an accent', () {
      final a = one('x̂') as AccentNode;
      expect(a.accent, '^');
      expect((a.base as SymbolNode).text, 'x');
    });

    test(r'\not negates a relation', () {
      expect((one(r'\not=') as SymbolNode).text, '≠');
      expect((one(r'\not\in') as SymbolNode).text, '∉');
      expect((one(r'\not\prec') as SymbolNode).text, '⊀');
      expect((one(r'\not\models') as SymbolNode).text, '⊭');
    });
  });

  group('scripts', () {
    test('sub and sup in either order', () {
      final a = one('x_i^2') as ScriptsNode;
      final b = one('x^2_i') as ScriptsNode;
      expect(a.dump(), b.dump());
      expect((a.sub as SymbolNode).text, 'i');
      expect((a.sup as SymbolNode).text, '2');
    });

    test('primes', () {
      final s = one("f''") as ScriptsNode;
      expect(s.sup!.dump(), contains('′'));
      final t = one("f'^2") as ScriptsNode;
      expect((t.sup as RowNode).nodes, hasLength(2));
    });

    test('a script without a base', () {
      final s = one('^2') as ScriptsNode;
      expect(s.base, isNull);
    });

    test('Unicode superscripts and subscripts', () {
      final s = one('x²') as ScriptsNode;
      expect(s.sup!.dump(), contains('"2"'));
      final t = one('a₁₂') as ScriptsNode;
      expect((t.sub as RowNode).nodes, hasLength(2));
    });

    test('double superscript is an error but keeps both', () {
      final r = parseLatex('x^a^b');
      expect(r.errors.single.code, 'doubleSuperscript');
      expect(r.dump(), allOf(contains('"a"'), contains('"b"')));
    });

    test(r'\limits and \nolimits on operators', () {
      final s = one(r'\int\limits_0^1') as ScriptsNode;
      expect((s.base as OpNode).limits, LimitsMode.limits);
      final t = one(r'\sum\nolimits_i') as ScriptsNode;
      expect((t.base as OpNode).limits, LimitsMode.noLimits);
    });

    test(r'\limits after a non-operator is an error', () {
      expect(
        parseLatex(r'x\limits').errors.single.code,
        'limitsWithoutOperator',
      );
    });
  });

  group('operators', () {
    test('sum takes limits by default, integral does not', () {
      expect((one(r'\sum') as OpNode).limitsByDefault, isTrue);
      expect((one(r'\int') as OpNode).limitsByDefault, isFalse);
    });

    test('typed ∑ and ∫ behave like \\sum and \\int', () {
      expect((one('∑') as OpNode).limitsByDefault, isTrue);
      expect((one('∫') as OpNode).limitsByDefault, isFalse);
      expect((one(r'\intop') as OpNode).limitsByDefault, isTrue);
    });

    test('named operators', () {
      final lim = one(r'\lim') as OpNode;
      expect(lim.isSymbol, isFalse);
      expect(lim.limitsByDefault, isTrue);
      expect((one(r'\sin') as OpNode).limitsByDefault, isFalse);
    });

    test(r'\operatorname and \operatorname*', () {
      expect((one(r'\operatorname{f}') as OpNode).limitsByDefault, isFalse);
      expect((one(r'\operatorname*{f}') as OpNode).limitsByDefault, isTrue);
    });

    test(r'\mathop of a single symbol is a symbol operator', () {
      final op = one(r'\mathop{\star}') as OpNode;
      expect(op.isSymbol, isTrue);
      expect(op.limitsByDefault, isTrue);
    });
  });

  group('fractions', () {
    test(r'\frac with braced and single-token arguments', () {
      final f = one(r'\frac12') as FracNode;
      expect((f.numerator as SymbolNode).text, '1');
      expect((f.denominator as SymbolNode).text, '2');
    });

    test(r'\dfrac and \tfrac force style', () {
      expect((one(r'\dfrac ab') as FracNode).style, MathStyle.display);
      expect((one(r'\tfrac ab') as FracNode).style, MathStyle.text);
    });

    test('binomials have no bar and parentheses', () {
      final b = one(r'\binom nk') as FracNode;
      expect(b.hasBar, isFalse);
      expect((b.leftDelim, b.rightDelim), ('(', ')'));
    });

    test('infix commands split their group', () {
      final f = one(r'{a+b \over c}') as RowNode;
      final frac = f.nodes.single as FracNode;
      expect((frac.numerator as RowNode).nodes, hasLength(3));
      expect(one(r'{n \choose k}').dump(), contains('left="("'));
      expect(one(r'{a \above 2pt b}').dump(), contains('bar=2pt'));
    });

    test(r'\genfrac', () {
      final g = one(r'\genfrac(]{0pt}{2}ab') as FracNode;
      expect(g.leftDelim, '(');
      expect(g.rightDelim, ']');
      expect(g.hasBar, isFalse);
      expect(g.style, MathStyle.script);
    });

    test(r'\cfrac alignment', () {
      final c = one(r'\cfrac[l]{1}{x}') as FracNode;
      expect(c.continued, isTrue);
      expect(c.numeratorAlign, 'l');
    });
  });

  group('radicals', () {
    test(r'\sqrt with and without index', () {
      expect((one(r'\sqrt x') as SqrtNode).index, isNull);
      final s = one(r'\sqrt[3]{x}') as SqrtNode;
      expect(s.index!.dump(), contains('"3"'));
    });

    test(r'\root … \of', () {
      final s = one(r'\root 3 \of x') as SqrtNode;
      expect(s.index!.dump(), contains('"3"'));
    });
  });

  group('delimiters', () {
    test(r'\left \middle \right', () {
      final lr = one(r'\left( a \middle| b \right]') as LeftRightNode;
      expect((lr.left, lr.right), ('(', ']'));
      expect(lr.body.nodes.whereType<MiddleNode>(), hasLength(1));
    });

    test('null delimiter', () {
      final lr = one(r'\left. x \right|') as LeftRightNode;
      expect(lr.left, '.');
    });

    test(r'missing \right is an error when the input is complete', () {
      final r = parseLatex(r'{\left( x}');
      expect(r.errors.map((e) => e.code), contains('missingRight'));
    });

    test('sized delimiters', () {
      final d = one(r'\Biggl(') as DelimSizeNode;
      expect(d.size, 4);
      expect(d.atom, AtomType.open);
      expect((one(r'\bigm|') as DelimSizeNode).atom, AtomType.rel);
    });

    test('invalid delimiter is reported', () {
      expect(
        parseLatex(r'\left x \right)').errors.first.code,
        'invalidDelimiter',
      );
    });
  });

  group('accents and decorations', () {
    test('math accents', () {
      final a = one(r'\hat x') as AccentNode;
      expect(a.accent, '^');
      expect(a.stretchy, isFalse);
      expect((one(r'\widehat{xy}') as AccentNode).stretchy, isTrue);
      expect((one(r'\utilde{x}') as AccentNode).under, isTrue);
    });

    test('braces with labels', () {
      final s = one(r'\overbrace{a+b}^{n}') as ScriptsNode;
      expect(s.base, isA<BraceNode>());
      expect((s.base! as BraceNode).over, isTrue);
    });

    test('stacking', () {
      expect((one(r'\stackrel{!}{=}') as OverUnderNode).atom, AtomType.rel);
      expect((one(r'\underset{a}{b}') as OverUnderNode).under, isNotNull);
    });

    test('extensible arrows', () {
      final x = one(r'\xrightarrow[b]{a}') as ExtArrowNode;
      expect(x.above, isNotNull);
      expect(x.below, isNotNull);
      expect((one(r'\xleftarrow{}') as ExtArrowNode).above, isNull);
    });

    test('enclosures', () {
      expect((one(r'\cancel x') as EncloseNode).notations, {
        'updiagonalstrike',
      });
      expect((one(r'\bcancel x') as EncloseNode).notations, {
        'downdiagonalstrike',
      });
      expect((one(r'\xcancel x') as EncloseNode).notations, {
        'updiagonalstrike',
        'downdiagonalstrike',
      });
      final c = one(r'\fcolorbox{red}{#00ff0080}{x}') as EncloseNode;
      expect(c.borderColor, const LatexColor(0xFFFF0000));
      expect(c.background, const LatexColor(0x8000FF00));
    });
  });

  group('style, size, font, colour', () {
    test('switches take the rest of the group', () {
      final r = one(r'{a \displaystyle b c}') as RowNode;
      expect(r.nodes.first, isA<SymbolNode>());
      final style = r.nodes.last as StyleNode;
      expect(style.body.nodes, hasLength(2));
    });

    test(r'\color switch and \textcolor', () {
      expect(one(r'\color{red} ab'), isA<ColorNode>());
      expect(nodes(r'\textcolor{blue}{a}b'), hasLength(2));
    });

    test('colour models', () {
      final c = one(r'\textcolor[rgb]{1,0,0}{x}') as ColorNode;
      expect(c.color, const LatexColor(0xFFFF0000));
      expect(
        (one(r'\textcolor[HTML]{00FF00}{x}') as ColorNode).color,
        const LatexColor(0xFF00FF00),
      );
    });

    test('invalid colour is reported', () {
      expect(
        parseLatex(r'\textcolor{notacolor}{x}').errors.single.code,
        'invalidColor',
      );
    });

    test(r'colorIsTextColor makes \color take an argument', () {
      final r = parseLatex(
        r'\color{red}{a}b',
        options: const ParseOptions(colorIsTextColor: true),
      );
      expect(r.root.nodes, hasLength(2));
    });

    test('fonts', () {
      expect((one(r'\mathbb R') as FontNode).font, 'mathbb');
      expect((one(r'\Bbb R') as FontNode).font, 'mathbb');
      expect((one(r'\bm x') as FontNode).font, 'boldsymbol');
      expect((one(r'{\bf x}') as RowNode).nodes.single, isA<FontNode>());
    });

    test('sizes', () {
      expect((one(r'\Huge x') as SizeNode).size, 11);
      expect((one(r'\tiny x') as SizeNode).size, 1);
    });
  });

  group('text mode', () {
    test('text is one run including spaces', () {
      final t = one(r'\text{hello world}') as TextGroupNode;
      final run = t.body.nodes.single as TextNode;
      expect(run.text, 'hello world');
    });

    test('Arabic text stays one run with its marks', () {
      final t = one(r'\text{كَتَبَ الطالبُ}') as TextGroupNode;
      expect((t.body.nodes.single as TextNode).text, 'كَتَبَ الطالبُ');
    });

    test('math inside text', () {
      final t = one(r'\text{if $x>0$ then}') as TextGroupNode;
      expect(t.body.nodes, hasLength(3));
      expect(t.body.nodes[1], isA<RowNode>());
      final u = one(r'\text{and \(y\)}') as TextGroupNode;
      expect(u.body.nodes, hasLength(2));
    });

    test('ligatures in roman text, not in typewriter', () {
      expect(dump(r"\text{a--b---c ``d''}"), contains('a–b—c “d”'));
      expect(dump(r'\texttt{a--b}'), contains('a--b'));
    });

    test('text accents compose into the run', () {
      final t = one(r'''\text{caf\'e na\"ive}''') as TextGroupNode;
      // Composed to NFC: precomposed é and ï.
      expect((t.body.nodes.single as TextNode).text, 'caf\u00e9 na\u00efve');
    });

    test('text symbols join the run', () {
      final t = one(r'\text{50\% \textdollar}') as TextGroupNode;
      expect((t.body.nodes.single as TextNode).text, r'50% $');
    });

    test('non-breaking space', () {
      final t = one(r'\text{a~b}') as TextGroupNode;
      expect((t.body.nodes.single as TextNode).text, 'a b');
    });

    test('font commands in text', () {
      final f = one(r'\textbf{x}') as FontNode;
      expect(f.font, 'textbf');
      expect(f.body, isA<TextGroupNode>());
    });

    test(r'\verb', () {
      final v = one(r'\verb|\frac{a}|') as VerbNode;
      expect(v.text, r'\frac{a}');
      expect((one(r'\verb*+a b+') as VerbNode).starred, isTrue);
    });
  });

  group('spacing and breaks', () {
    test('fixed spaces', () {
      expect(
        (one(r'\,') as SpaceNode).width,
        const Dimension(3, LengthUnit.mu),
      );
      expect(
        (one(r'\quad') as SpaceNode).width,
        const Dimension(1, LengthUnit.em),
      );
      expect(
        (one(r'\!') as SpaceNode).width,
        const Dimension(-3, LengthUnit.mu),
      );
    });

    test('explicit widths', () {
      expect(
        (one(r'\hspace{1.5em}') as SpaceNode).width,
        const Dimension(1.5, LengthUnit.em),
      );
      expect(
        (one(r'\kern-2pt') as SpaceNode).width,
        const Dimension(-2, LengthUnit.pt),
      );
      expect(
        (one(r'\mkern 18mu') as SpaceNode).width,
        const Dimension(18, LengthUnit.mu),
      );
      expect(
        (one(r'\hskip 1em plus 2em') as SpaceNode).width,
        const Dimension(1, LengthUnit.em),
      );
    });

    test('interword spaces', () {
      expect((one(r'\ ') as SpaceNode).spaceKind, SpaceKind.interword);
      expect((one('~') as SpaceNode).spaceKind, SpaceKind.nonBreaking);
    });

    test(r'\\ at top level is a line break with optional gap', () {
      final n = nodes(r'a\\[2pt]b');
      final br = n[1] as LineBreakNode;
      expect(br.gap, const Dimension(2, LengthUnit.pt));
    });

    test('penalties', () {
      expect((one(r'\nobreak') as BreakNode).penalty, 10000);
      expect((one(r'\allowbreak') as BreakNode).penalty, 0);
      expect((one(r'\penalty-500') as BreakNode).penalty, -500);
      expect((one(r'\linebreak') as BreakNode).penalty, -10000);
    });

    test(r'\rule', () {
      final r = one(r'\rule[1pt]{2em}{3ex}') as RuleNode;
      expect(r.shift, const Dimension(1, LengthUnit.pt));
      expect(r.width, const Dimension(2, LengthUnit.em));
    });
  });

  group('boxes', () {
    test('phantoms', () {
      final h = one(r'\hphantom{x}') as PhantomNode;
      expect((h.keepWidth, h.keepHeight), (true, false));
      final v = one(r'\vphantom{x}') as PhantomNode;
      expect((v.keepWidth, v.keepHeight), (false, true));
    });

    test('smash variants', () {
      final t = one(r'\smash[t]{x}') as SmashNode;
      expect((t.height, t.depth), (true, false));
    });

    test('laps', () {
      expect((one(r'\mathllap{x}') as LapNode).side, 'left');
      expect((one(r'\rlap{x}') as LapNode).side, 'right');
      expect((one(r'\clap{x}') as LapNode).side, 'center');
    });

    test('raise and lower', () {
      expect(
        (one(r'\raisebox{1em}{x}') as RaiseNode).shift,
        const Dimension(1, LengthUnit.em),
      );
      expect(
        (one(r'\lower 2pt\hbox{x}') as RaiseNode).shift,
        const Dimension(-2, LengthUnit.pt),
      );
    });

    test(r'\mathchoice', () {
      expect(one(r'\mathchoice{a}{b}{c}{d}'), isA<MathChoiceNode>());
    });

    test('class overrides', () {
      expect((one(r'\mathrel{x}') as ClassNode).atom, AtomType.rel);
    });
  });

  group('environments', () {
    test('matrix rows and cells', () {
      final a =
          one(r'\begin{pmatrix} a & b \\ c & d \end{pmatrix}') as ArrayNode;
      expect(a.rows, hasLength(2));
      expect(a.rows.first.cells, hasLength(2));
      expect((a.leftDelim, a.rightDelim), ('(', ')'));
    });

    test('a trailing \\\\ does not add an empty row', () {
      final a = one(r'\begin{matrix} a \\ b \\ \end{matrix}') as ArrayNode;
      expect(a.rows, hasLength(2));
    });

    test('starred matrix alignment', () {
      final a = one(r'\begin{bmatrix*}[r] 1 \end{bmatrix*}') as ArrayNode;
      expect(a.columns.single.toString(), 'r');
    });

    test('array column spec, rules and repetition', () {
      final a =
          one(r'\begin{array}{|c:*{2}{l}@{}r|} \hline a \\ \hdashline \end{array}')
              as ArrayNode;
      expect(a.columns.map((c) => c.toString()).take(5), [
        '|',
        'c',
        ':',
        'l',
        'l',
      ]);
      expect(a.rows.first.linesAbove.single.style, LineStyle.solid);
      expect(a.linesBelow.single.style, LineStyle.dashed);
    });

    test('p, m and b columns hold text cells of a given width', () {
      final a =
          one(r'\begin{array}{p{5em}m{2cm}b{1in}c} a b & c & d & x \end{array}')
              as ArrayNode;
      final cols = a.columns.whereType<AlignColumn>().toList();
      expect(
        [for (final c in cols) c.toString()],
        ['p{5em}', 'm{2cm}', 'b{1in}', 'c'],
      );
      expect(cols[0].isParagraph, isTrue);
      expect(cols[3].isParagraph, isFalse);
      final cells = a.rows.single.cells;
      expect((cells[0] as RowNode).nodes.single, isA<TextGroupNode>());
      expect((cells[3] as RowNode).nodes.single, isNot(isA<TextGroupNode>()));
      expect(
        parseLatex(r'\begin{array}{p{wide}} a \end{array}').errors.single.code,
        'invalidColumnSpec',
      );
    });

    test(r'\cline and \multicolumn', () {
      final a =
          one(
                r'\begin{array}{cc} \multicolumn{2}{c}{x} \\ \cline{1-2} a & b \end{array}',
              )
              as ArrayNode;
      expect(a.rows.first.cells.single.dump(), contains('multicolumn'));
      expect(a.rows[1].linesAbove.single.fromColumn, 1);
    });

    test('cases', () {
      final a =
          one(r'\begin{cases} 1 & x>0 \\ 0 & \text{else} \end{cases}')
              as ArrayNode;
      expect(a.arrayKind, ArrayKind.cases);
      expect(a.leftDelim, '{');
    });

    test('align numbering, tags and labels per row', () {
      final a =
          one(
                r'\begin{align} a &= b \label{x} \\ c &= d \notag \\ e &= f \tag{*} \end{align}',
              )
              as ArrayNode;
      expect(a.rows[0].numbered, isTrue);
      expect(a.rows[0].label, 'x');
      expect(a.rows[1].numbered, isFalse);
      expect(a.rows[2].tag, isNotNull);
      expect(a.rows[2].numbered, isFalse);
    });

    test('starred environments are not numbered', () {
      final a = one(r'\begin{align*} a \\ b \end{align*}') as ArrayNode;
      expect(a.rows.every((r) => !r.numbered), isTrue);
    });

    test('multline numbers only the last row', () {
      final a =
          one(r'\begin{multline} a \\ b \\ c \end{multline}') as ArrayNode;
      expect(a.rows.map((r) => r.numbered), [false, false, true]);
    });

    test('row gaps', () {
      final a = one(r'\begin{matrix} a \\[1em] b \end{matrix}') as ArrayNode;
      expect(a.rows.first.gap, const Dimension(1, LengthUnit.em));
    });

    test(r'\arraystretch is recorded', () {
      final a =
          nodes(r'\def\arraystretch{1.5}\begin{matrix}a\end{matrix}').single
              as ArrayNode;
      expect(a.arrayStretch, 1.5);
    });

    test('nested environments', () {
      final a =
          one(r'\begin{pmatrix} \begin{matrix} a \end{matrix} & b \end{pmatrix}')
              as ArrayNode;
      expect(a.rows.single.cells.first.dump(), contains('env="matrix"'));
    });

    test('CD arrows', () {
      final a = one(r'\begin{CD} A @>f>> B \\ @VgVV \end{CD}') as ArrayNode;
      final arrow = a.rows.first.cells[1] as CdArrowNode;
      expect(arrow.direction, 'right');
      expect(arrow.first, isNotNull);
      expect((a.rows[1].cells[1] as CdArrowNode).direction, 'down');
    });

    test(r'\substack', () {
      final a = one(r'\substack{a\\b}') as ArrayNode;
      expect(a.arrayKind, ArrayKind.substack);
      expect(a.rows, hasLength(2));
    });

    test('unknown environment is an error but still renders its body', () {
      final r = parseLatex(r'\begin{foo} a & b \end{foo}');
      expect(r.errors.single.code, 'unknownEnvironment');
      expect(r.dump(), contains('"a"'));
    });

    test('mismatched end is reported', () {
      expect(
        parseLatex(r'\begin{matrix} a \end{pmatrix}').errors.single.code,
        'mismatchedEnvironment',
      );
    });
  });

  group('formula numbering', () {
    test(r'\tag and \label on the formula', () {
      final r = parseLatex(r'x \tag{1.2} \label{eq}');
      expect(r.tag, isNotNull);
      expect(r.label, 'eq');
      expect(r.root.nodes, hasLength(1));
    });

    test(r'\tag inside an environment does not leak out', () {
      final r = parseLatex(r'\begin{aligned} a \tag{1} \end{aligned}');
      expect(r.tag, isNull);
    });

    test(r'multiple \tag is an error', () {
      expect(parseLatex(r'x\tag{1}\tag{2}').errors.single.code, 'multipleTag');
    });

    test('references', () {
      expect((one(r'\eqref{a}') as RefNode).parenthesized, isTrue);
    });
  });

  group('trust', () {
    test('untrusted links render their content with a warning', () {
      final r = parseLatex(r'\href{https://a.b}{x}');
      expect(r.hasErrors, isFalse);
      expect(r.diagnostics.single.code, 'untrusted');
      expect(r.root.nodes.single, isA<RowNode>());
    });

    test('trusted links', () {
      final r = parseLatex(
        r'\href{https://a.b/c\%20d}{x}',
        options: const ParseOptions(trust: true),
      );
      expect((r.root.nodes.single as LinkNode).url, 'https://a.b/c%20d');
    });

    test('trust callback sees the protocol', () {
      final seen = <String?>[];
      parseLatex(
        r'\href{javascript:alert(1)}{x}\url{/rel}',
        options: ParseOptions(
          trustCallback: (c) {
            seen.add(c.protocol);
            return c.protocol == 'https';
          },
        ),
      );
      expect(seen, ['javascript', '_relative']);
    });

    test(r'untrusted \includegraphics is an error node', () {
      expect(one2(r'\includegraphics{a.png}'), isA<ErrorNode>());
    });

    test('trusted html hooks', () {
      final r = parseLatex(
        r'\htmlClass{step-1}{x}',
        options: const ParseOptions(trust: true),
      );
      final h = r.root.nodes.single as HtmlNode;
      expect((h.attribute, h.value), ('class', 'step-1'));
    });
  });

  group('spans', () {
    test('every node points at its source', () {
      const src = r'a+\frac{b}{c}';
      final r = parseLatex(src);
      final frac = r.root.nodes.last as FracNode;
      expect(frac.span.textOf(src), r'\frac{b}{c}');
      expect(frac.numerator.span.textOf(src), '{b}');
    });

    test('macro output points at the macro call', () {
      const src = r'\def\x{y}\x';
      final r = parseLatex(src);
      expect(r.root.nodes.single.span.textOf(src), r'\x');
    });

    test('spans map back through CRLF normalization', () {
      const src = 'a\r\n+b';
      final r = parseLatex(src);
      final b = r.root.nodes.last;
      expect(r.originalSpan(b.span).textOf(src), 'b');
    });
  });
}

MathNode one2(String input) => parseLatex(input).root.nodes.single;
