import 'dart:math' as math;

import 'package:test/test.dart';
import 'package:val_latex/advanced.dart'
    show coreMathSymbols, mathSymbols, textSymbols;
import 'package:val_latex/src/source/nfc.dart';
import 'package:val_latex/val_latex.dart';

/// One example per command added from LaTeX packages, with arguments.
const _examples = [
  // amsmath, amsxtra
  r'\Hat{\Hat{A}} \Acute{a} \Bar{a} \Breve{a} \Check{a} \Ddot{a} \Dot{a}'
      r' \Grave{a} \Tilde{a} \Vec{a}',
  r'\begin{pmatrix} a & b & c \\ \hdotsfor{3} \end{pmatrix}',
  r'\idotsint \dotsint \sqrt[\leftroot{2}\uproot{2}3]{x} a\mspace{12mu}b'
      r' \overunderset{a}{b}{=} \AmS',
  r'{n \overwithdelims() k} {n \atopwithdelims[] k}'
      r' {n \abovewithdelims\{\} 1pt k}',
  r'\begin{multline} a \\ \shoveleft{+c} \\ \shoveright{+d} \raisetag{2pt}'
      r' \end{multline}',
  r'a = b \eqno (1)',
  r'\displaybreak \allowdisplaybreaks[1] \nobreakdash \thetag{3}'
      r' a \relbar\joinrel\Relbar b \sqrtsign{x} \skew{2}{\hat}{A}',
  r'x\sphat x\spcheck x\sptilde x\spdot x\spddot x\spdddot x\spbreve',
  // mathtools
  r'a \ordinarycolon b \colondash c \Colondash d \dashcolon e \Dashcolon f'
      r' \Approxcolon g \Simcolon h',
  r'\begin{align*} \MoveEqLeft a \\ \ArrowBetweenLines & = c \\'
      r' \Aboxed{d & = e} \\ \vdotswithin{=} \end{align*}',
  r'\adjustlimits\lim_{n} \sup_{m} \cramped{x^2} \crampedclap{y}'
      r' \mathmakebox[2em]{x} \mathmbox{y} \smashoperator{\sum_{i}} x',
  r'\splitfrac{a+b}{+c} \splitdfrac{a}{b}',
  r'A \xlongrightarrow{f} B \xLongleftarrow{g} C \xLongleftrightarrow{h} D',
  r'\begin{multlined}[b] a \\ b \end{multlined}'
      r' \begin{smallmatrix*}[r] -1 & 2 \end{smallmatrix*}'
      r' \begin{crampedsubarray}{c} i \\ j \end{crampedsubarray}',
  r'\begin{spreadlines}{1em} a \end{spreadlines}',
  r'\begin{xalignat}{2} a &= b & c &= d \end{xalignat}',
  // amsthm, tensor, slashed, centernot, bm, upgreek, unicode-math
  r'\begin{proof}[Proof of 1] Since $x>0$. \end{proof}',
  r'\tensor{T}{^a_b^c} \tensor*{T}{^a_b} T\indices{^a_b} \nuclide[14][6]{C}',
  r'\slashed{D} a \centernot\longrightarrow b \hm{x}',
  r'\upalpha \Upgamma \mupbeta \mupOmega',
  r'\lbag x \rbag \fint \sslash \lBrack a \rBrack \overbar{x}'
      r' \widebreve{xy} \ocirc{a}',
  // stmaryrd, wasysym, esint, kernel
  r'\Lbag x \Rbag \oast \varoplus \lightning \bindnasrepma \fatsemi',
  r'\smiley \aries \permil \cent \Bowtie \apprle \LHD',
  r'\ointclockwise \varointctrclockwise \varoiint \ointop',
  r'\left\Arrowvert x \right\bracevert \left\arrowvert y \right.',
  // diffcoeff, commath, units, accents, nccmath
  r'\diff{y}{x} \diff[2]{y}{x} \diffp[2,1]{f}{x,y} \diff{y}{x}[0] \difs{y}{x}'
      r' \difc{y}{x} \diffp*{f}{x} \dl{x} \jacob{u,v}{x,y} \difsp{f}{x}'
      r' \difcp{f}{x} \diffr{y}{x} \difl{x}',
  r'\od{f}{x} \pd[2]{f}{x} \dod{y}{t} \tod{y}{t} \dpd{u}{v} \tpd{u}{v} \dif x'
      r' \Dif x \del{x} \sbr{x} \cbr{y} \envert{x} \enVert{v} \intoo{a,b}'
      r' \intcc{a,b} \intco{a,b} \intoc{a,b} \fullfunction{f}{X}{Y}{x}{y}',
  r'\unitfrac[5]{m}{s} \accentset{\star}{x} \underaccent{\tilde}{y}'
      r' \undertilde{z} \ring{a}',
  r'\medmath{\frac{a}{b}} \medop{\sum} \medint \mfrac{1}{2} \mbinom{n}{k}'
      r' \underrel{=}{\text{def}} \eqalign{a&=b\cr c&=d} \useshortskip',
  r'\begin{mmatrix} a & b \end{mmatrix} \begin{medsize} x \end{medsize}'
      r' \begin{fleqn} y \end{fleqn} \begin{ceqn} z \end{ceqn}',
  r'\begin{numcases}{f(x)=} 1 & if $x>0$ \\ 0 & otherwise \end{numcases}',
  r'\begin{subnumcases}{g=} a & b \end{subnumcases}',
  r'\begin{empheq}[box=\fbox]{align} a &= b \end{empheq}',
  r'\begin{empheq}[left=\empheqlbrace]{align} a &= b \\ c &= d \end{empheq}',
  // textcomp and LaTeX's text symbols and accents
  r'\text{\textpm 1 \guillemetleft x\guillemetright \textnumero 5 \t{oo}'
      r' \capitalacute{E} \IJ\ij \SS \textonehalf \textcopyleft'
      r' \textthreeoldstyle \newtie{ab}}',
];

void main() {
  test('every example parses without errors', () {
    for (final tex in _examples) {
      final r = parseLatex(tex);
      expect(
        r.diagnostics.where((d) => d.severity == Severity.error),
        isEmpty,
        reason: tex,
      );
    }
  });

  test('every example round-trips through toLatex', () {
    for (final tex in _examples) {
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

  test('every prefix of every example lays out while it streams in', () {
    for (final tex in _examples) {
      for (var i = 1; i <= tex.length; i++) {
        final prefix = tex.substring(0, i);
        expect(
          () => renderLatex(
            prefix,
            parseOptions: const ParseOptions(streaming: true),
          ),
          returnsNormally,
          reason: prefix,
        );
      }
    }
  });

  group('unicode-math', () {
    test('its names come with their classes', () {
      expect(mathSymbols[r'\lbag']!.atom, AtomType.open);
      expect(mathSymbols[r'\sslash']!.atom, AtomType.bin);
      expect(mathSymbols[r'\fint']!.atom, AtomType.op);
      expect(mathSymbols[r'\fint']!.text, '⨏');
    });

    test('LaTeX names keep their meaning and their place in toLatex', () {
      // ≤ is \le, not a unicode-math alias.
      expect(
        toLatex(parseLatex('a ≤ b ⩽ c'), ascii: true),
        r'a\le b\leqslant c',
      );
      for (final name in coreMathSymbols.keys) {
        expect(mathSymbols[name], same(coreMathSymbols[name]), reason: name);
      }
    });

    test('upright letters stay upright', () {
      expect(parseLatex(r'\mupalpha').dump(), contains('mathrm'));
      expect(parseLatex(r'\upalpha').dump(), contains('mathrm'));
    });
  });

  test("siunitx's unit abbreviations and binary prefixes", () {
    for (final (tex, out) in [
      (
        r'\SI{5}{\kg\m\per\s\squared}',
        r'{5\,\mathrm{kg}\,\mathrm{m}\,\mathrm{s}^{-2}}',
      ),
      (r'\qty{3}{\kHz}', r'{3\,\mathrm{kHz}}'),
      (r'\unit{\mmol\per\L}', r'{\mathrm{mmol}\,\mathrm{L}^{-1}}'),
      (r'\si{\kibi\byte}', r'{\mathrm{KiB}}'),
      (r'\qty{10}{\kWh}', r'{10\,\mathrm{kWh}}'),
      (r'\unit{\pm}', r'{\mathrm{pm}}'),
    ]) {
      expect(toLatex(parseLatex(tex)), out, reason: tex);
    }
  });

  test('subequations letters the numbers of the environment it wraps', () {
    const tex =
        r'\begin{subequations} \begin{align} a&=b \\ c&=d \end{align}'
        r' \end{subequations}';
    final l = renderLatex(
      tex,
      layoutOptions: const LayoutOptions(displayMode: true),
    );
    expect(l.equationNumbers, hasLength(2));
    final a = parseLatex(tex).root.nodes.single as ArrayNode;
    expect((a.environment, a.container), ('align', 'subequations'));
    expect(
      toLatex(parseLatex(tex)),
      startsWith(r'\begin{subequations} \begin{align}'),
    );
  });

  test(r"mhchem's \bond types and math in charges", () {
    for (final type in [
      '-', '1', '=', '2', '#', '3', '~', '~-', '~--', '~=', '-~-', //
      '...', '....', '->', '<-',
    ]) {
      final r = parseLatex('\\ce{A\\bond{$type}B}');
      expect(r.diagnostics, isEmpty, reason: type);
    }
    expect(toLatex(parseLatex(r'\ce{NO3^{$-$}}')), r'{\mathrm{NO}_{3}^{-}}');
  });

  test(r'\DeclarePairedDelimiterX and its \delimsize', () {
    expect(
      toLatex(
        parseLatex(
          r'\DeclarePairedDelimiterX\inner[2]\langle\rangle'
          r'{#1\,\delimsize\vert\,#2} \inner*{a}{b} \inner[\big]{a}{b}',
        ),
      ),
      r'\left\langle a\,\middle|\,b\right\rangle'
      r'\bigl\langle{a\,\big|\,b}\bigr\rangle',
    );
    expect(
      toLatex(
        parseLatex(
          r'\DeclarePairedDelimiterXPP\Prob[1]{\mathbb{P}}(){}{#1} \Prob{X}',
        ),
      ),
      r'\mathbb{P}\mathopen{(}{X}\mathclose{)}',
    );
  });

  test(r'\multirow centres its text on its rows and takes no height', () {
    double height(String tex) {
      final l = renderLatex(tex);
      return l.height + l.depth;
    }

    expect(
      height(
        r'\begin{tabular}{ll} \multirow{2}{*}{Group} & a \\ & b \end{tabular}',
      ),
      closeTo(height(r'\begin{tabular}{ll} & a \\ & b \end{tabular}'), 1e-9),
    );
  });

  group('layout of package commands', () {
    double w(String tex) => renderLatex(tex).width;
    double h(String tex) => renderLatex(tex).height;

    test(r'\slashed draws a slash on the symbol', () {
      expect(parseLatex(r'\slashed{D}').dump(), contains('slash'));
      expect(w(r'\slashed{D}'), closeTo(w('D'), 1e-9));
    });

    test(r'<{…} ends every cell of its column', () {
      expect(
        parseLatex(r'\begin{array}{c<{^2}} x \end{array}').dump(),
        contains('scripts base:(sym text="x"'),
      );
      expect(
        parseLatex(r'\begin{tabular}{l<{\%}} 50 \end{tabular}').dump(),
        contains('50%'),
      );
    });

    test(r'\cramped lowers superscripts', () {
      expect(h(r'\cramped{x^2}'), lessThan(h('x^2')));
    });

    test(r'\smashoperator lets limits overhang', () {
      const op = r'\sum_{1\le i\le n}';
      double d(String tex) => renderLatex(
        tex,
        layoutOptions: const LayoutOptions(displayMode: true),
      ).width;
      expect(d('a \\smashoperator{$op} b'), lessThan(d('a $op b')));
    });

    test(r'\mathmakebox, \MoveEqLeft, \leftroot, \uproot', () {
      expect(w(r'\mathmakebox[4em]{x}'), closeTo(4, 1e-9));
      expect(
        parseLatex(
          r'\begin{align*} \MoveEqLeft a \\ & = c \end{align*}',
        ).diagnostics,
        isEmpty,
      );
      expect(h(r'\sqrt[\uproot{4}3]{x}'), greaterThan(h(r'\sqrt[3]{x}')));
      expect(
        toLatex(parseLatex(r'\sqrt[\leftroot{2}\uproot{4}3]{x}')),
        r'\sqrt[\leftroot{2}\uproot{4}3]{x}',
      );
    });

    test('nccmath sizes are 80%', () {
      expect(
        w(r'\begin{mmatrix} a & b \end{mmatrix}'),
        closeTo(0.8 * w(r'\begin{matrix} a & b \end{matrix}'), 1e-6),
      );
    });

    test(r'\vdots is plain TeX'
        's three dots under a kern', () {
      expect(h(r'\vdots'), closeTo(1.5, 0.02));
    });

    test('captions are numbered when asked', () {
      const tex =
          r'\begin{table} \caption{R} \begin{tabular}{c} a \end{tabular} \end{table}';
      expect(
        toLatex(
          parseLatex(tex, options: const ParseOptions(captionLabel: 'Table')),
        ),
        contains('Table 1: R'),
      );
      expect(toLatex(parseLatex(tex)), isNot(contains('Table 1')));
    });
  });

  test(r'\multirow is centred on the real rows and wraps to its width', () {
    final a =
        parseLatex(
              r'\begin{tabular}{ll} \multirow{2}{2cm}{A longer group name} & a \\'
              r' & b \end{tabular}',
            ).root.nodes.single
            as ArrayNode;
    expect(a.rows.first.cells.first.toString(), contains('multirow'));
    expect(
      toLatex(
        parseLatex(
          r'\begin{tabular}{ll} \multirow[t]{2}{*}{G} & a \end{tabular}',
        ),
      ),
      contains(r'\multirow[t]{2}{*}{G}'),
    );
  });

  test(r'\hfill fills a table cell; \textsl is slanted', () {
    expect(parseLatex(r'\text{\textsl{x}}').dump(), contains('textsl'));
    final items = renderLatex(
      r'\begin{tabular}{l} a \hfill b \\ a much longer line \end{tabular}',
    ).items.whereType<TextItem>();
    final a = items.firstWhere((i) => i.text.trim() == 'a');
    final b = items.firstWhere((i) => i.text.trim() == 'b');
    // b is pushed to the right edge of the column.
    expect(b.x - a.x, greaterThan(5));
  });

  test('empheq: boxes, colours, material and delimiters', () {
    for (final tex in [
      r'\begin{empheq}[box=\fbox]{align} a &= b \\ c &= d \end{empheq}',
      r'\begin{empheq}[left={L(x)=\empheqlbrace}]{align} a &= b \end{empheq}',
      r'\begin{empheq}[box={\fcolorbox{red}{yellow}}]{align*} a &= b \end{empheq}',
      r'\begin{empheq}[innerbox=\colorbox{yellow}, right=\empheqrbrack]{align*}'
          r' a &= b \end{empheq}',
    ]) {
      final r = parseLatex(tex);
      expect(r.diagnostics, isEmpty, reason: tex);
      final back = toLatex(r);
      expect(renderLatex(back).width, closeTo(renderLatex(tex).width, 1e-6));
    }
    expect(
      renderLatex(
        r'\begin{empheq}[box=\fbox]{align} a &= b \\ c &= d \end{empheq}',
        layoutOptions: const LayoutOptions(displayMode: true),
      ).equationNumbers,
      hasLength(2),
    );
  });

  test('empheq: box frames the material, innerbox only the equations', () {
    // The frame's left edge, and the first glyph's.
    (double, double) edges(String tex) {
      final l = renderLatex(tex);
      final frame = l.items
          .whereType<RectItem>()
          .map((r) => r.x)
          .followedBy(
            l.items.whereType<PathItem>().expand(
              (p) => p.commands.whereType<MoveTo>().map((m) => m.x),
            ),
          )
          .reduce(math.min);
      final glyph = l.items
          .whereType<GlyphItem>()
          .map((g) => g.x)
          .reduce(math.min);
      return (frame, glyph);
    }

    final (outerFrame, outerGlyph) = edges(
      r'\begin{empheq}[box=\fbox, left=\empheqlbrace]{align} a &= b'
      r' \end{empheq}',
    );
    expect(outerFrame, lessThan(outerGlyph), reason: 'brace inside the box');
    final (innerFrame, innerGlyph) = edges(
      r'\begin{empheq}[innerbox=\fbox, left=\empheqlbrace]{align} a &= b'
      r' \end{empheq}',
    );
    expect(innerGlyph, lessThan(innerFrame), reason: 'brace outside the box');
    for (final tex in [
      r'\begin{empheq}[box=\fbox, left={L=\empheqlbrace}]{align} a &= b'
          r' \end{empheq}',
      r'\begin{empheq}[box=\fbox, innerbox=\fbox, left=\empheqlbrace]{align}'
          r' a &= b \end{empheq}',
    ]) {
      final written = toLatex(parseLatex(tex));
      expect(written, startsWith(r'\begin{empheq}[box=\fbox'), reason: tex);
      expect(toLatex(parseLatex(written)), written);
    }
  });

  test("diffcoeff's variants", () {
    for (final (tex, out) in [
      (
        r'\diff.D.{f}{t} \diff{y}{x}',
        r'{\frac{\mathrm{D}f}{\mathrm{D}t}}{\frac{\mathrm{d}y}{\mathrm{d}x}}',
      ),
      (r'\diff.t.{y}{x}', r'{\tfrac{\mathrm{d}y}{\mathrm{d}x}}'),
      (
        r'\diff.].{y}{x}[0]',
        r'{\left[\mkern1mu \frac{\mathrm{d}y}{\mathrm{d}x}\mkern1mu \right]_{0}}',
      ),
      (
        r'\difs.s.{y}{x}',
        r'{{}^{\mathrm{d}y}\mkern-2mu /\mkern-1mu {}_{\mathrm{d}x}}',
      ),
      (r'\dl.+.{x,y}', r'{\mathrm{d}x+\mathrm{d}y}'),
      (r'\dl.dn.[2]{x}', r'{\,\mathrm{d}^{2}x}'),
      // The spacing keys: var-sup-nudge, op-order-nudge, sub-nudge,
      // derivand-sep (long or appended derivands), term separators.
      (
        r'\diffp[2,1]{f}{x,y}',
        r'{\frac{\partial^{\mkern1mu 3}f}{\partial x^{\mkern1mu 2}'
            r'\mkern-1mu \mkern2mu \mkern-1mu \partial y}}',
      ),
      (
        r'\diff{y}{x}[0]',
        r'{\left(\frac{\mathrm{d}y}{\mathrm{d}x}\right)_{\mkern-5mu 0}}',
      ),
      (r'\diffp*{f}{x}', r'{\frac{\partial}{\partial x}\mkern3mu f}'),
      (r'\difsp{f}{x}', r'{\partial f/\partial x}'),
      // cc coalesces the variables; *op-set-left; difcc-var-ord.
      (
        r'\difcp.cc.[2,1]{f}{x,y}',
        r'{\partial_{{}x^{2}y}^{\mkern1mu 3}\mkern1mu f}',
      ),
      (
        r'\difdef{fp}{L}{*op-set-left=true, *italic-nudge=3mu}'
            r' \diffp.L.*{f}{x}',
        r'{\frac{\mathrlap{\mkern3mu \partial}\hphantom{\partial x}}'
            r'{\partial x}\mkern3mu f}',
      ),
      (
        r'\difdef{cp}{}{difcc-var-ord=(#1)} \difcp.cc.[2]{f}{x}',
        r'{\partial_{{}x(2)}^{\mkern1mu 2}\mkern1mu f}',
      ),
      // op-symbol-alt: the denominator's operator.
      (r'\diff.n.{f}{x}', r'{\frac{\nabla f}{\mathrm{d}x}}'),
      (
        r'\difcp{f}{x,y}',
        r'{\partial_{{}x}\mkern1mu \partial_{{}y}\mkern1mu f}',
      ),
      (
        r'\diff[2]{y}{x+y}',
        r'{\frac{\mathrm{d}^{2}y}{\mathrm{d}\mathopen{}'
            r'\mathclose{\left(x+y\right)}^{\mkern-1mu 2}}}',
      ),
      (
        r'\difdef{f}{}{op-symbol=\mathrm{D}} \diff{y}{x}',
        r'{\frac{\mathrm{D}y}{\mathrm{D}x}}',
      ),
      (
        r'\difdef{f}{W}{op-symbol=\mathrm{w}} \diff.W.{f}{x}',
        r'{\frac{\mathrm{w}f}{\mathrm{w}x}}',
      ),
    ]) {
      expect(toLatex(parseLatex(tex)), out, reason: tex);
    }
  });

  test('numcases numbers its cases', () {
    final l = renderLatex(
      r'\begin{numcases}{f(x)=} 1 & if $x>0$ \\ 0 & otherwise \end{numcases}',
      layoutOptions: const LayoutOptions(displayMode: true),
    );
    expect(l.equationNumbers, hasLength(2));
  });

  test('every symbol is stored in NFC, as the parser reads input', () {
    final bad = [
      for (final MapEntry(:key, :value) in mathSymbols.entries)
        if (toNfc(value.text).$1 != value.text) key,
      for (final MapEntry(:key, :value) in textSymbols.entries)
        if (toNfc(value).$1 != value) key,
    ];
    expect(bad, isEmpty);
  });

  test(r'\eqno sets the rest of the row as the number', () {
    expect(toLatex(parseLatex(r'a = b \eqno (1)')), r'a=b\tag*{$(1)$}');
  });

  test('a proof keeps its source form', () {
    const tex = r'\begin{proof}[Proof of 1] Done. \end{proof}';
    expect(
      toLatex(parseLatex(tex)),
      r'\begin{proof}[Proof of 1] Done.\end{proof}',
    );
    expect(
      parseLatex(r'\begin{proof} x \end{proof}').dump(),
      contains('Proof'),
    );
  });

  group('mathtools tag forms', () {
    String numbers(String tex, {Map<String, String> labels = const {}}) {
      final l = renderLatex(tex, layoutOptions: LayoutOptions(labels: labels));
      return [
        for (final n in l.equationNumbers)
          n.box.items.whereType<TextItem>().map((t) => t.text).join(),
      ].join(' ');
    }

    test(r'\usetagform draws numbers, \tag and \eqref in its brackets', () {
      const form = r'\newtagform{brackets}{[}{]}\usetagform{brackets}';
      expect(
        numbers(form + r'\begin{align} a \\ b \tag{x} \end{align}'),
        '[1] [x]',
      );
      expect(numbers(r'\begin{align} a \end{align}'), '(1)');
      expect(
        numbers(form + r'\usetagform{default}\begin{align} a \end{align}'),
        '(1)',
      );
      final ref = renderLatex(
        form + r'\eqref{e}',
        layoutOptions: const LayoutOptions(labels: {'e': '4'}),
      );
      expect(ref.items.whereType<TextItem>().map((t) => t.text).join(), '[4]');
    });

    test('a tag form with a format, written back', () {
      final r = parseLatex(
        r'\newtagform{bold}[\textbf]{(}{)}\usetagform{bold} x \tag{1}',
      );
      expect(r.diagnostics, isEmpty);
      expect(r.tagForm!.format, r'\textbf');
      final written = toLatex(r);
      expect(written, startsWith(r'\newtagform{bold}[\textbf]{(}{)}'));
      expect(toLatex(parseLatex(written)), written);
      final l = renderLatex(r'\newtagform{b}[\textbf]{(}{)}\usetagform{b} x');
      expect(l.equationNumbers, isEmpty);
    });

    test('an unknown tag form is an error', () {
      expect(parseLatex(r'\usetagform{nope} x').hasErrors, isTrue);
    });
  });

  test('stmaryrd and wasysym glyphs without Unicode are drawn as paths', () {
    for (final c in [
      r'\inplus',
      r'\niplus',
      r'\nplus',
      r'\subsetpluseq',
      r'\supsetpluseq',
      r'\merge',
      r'\moo',
      r'\curlywedgeuparrow',
      r'\curlywedgedownarrow',
      r'\curlyveeuparrow',
      r'\curlyveedownarrow',
      r'\leftrightarroweq',
      r'\bignplus',
      r'\bigparallel',
      r'\bell',
      r'\Leftcircle',
      r'\Rightcircle',
      r'\hexstar',
      r'\varhexstar',
      r'\VHF',
      r'\ataribox',
      r'\APLstar',
    ]) {
      final r = parseLatex(c);
      expect(r.diagnostics, isEmpty, reason: c);
      final l = renderLatex(c);
      expect(l.items.whereType<TextItem>(), isEmpty, reason: c);
      expect(l.items.whereType<PathItem>(), isNotEmpty, reason: c);
      expect(toSpeech(r), isNot(contains('unknown')), reason: c);
    }
    // Big operators grow in display style.
    double height(String tex, bool display) {
      final l = renderLatex(
        tex,
        layoutOptions: LayoutOptions(displayMode: display),
      );
      return l.height + l.depth;
    }

    expect(
      height(r'\bignplus', true),
      greaterThan(height(r'\bignplus', false)),
    );
  });

  test(r'\APLnot, \APLcirc, \APLvert strike over their argument', () {
    final l = renderLatex(r'\APLnot{x}');
    expect(l.width, closeTo(renderLatex('x').width, 1e-9));
    expect(l.items.whereType<GlyphItem>(), hasLength(2));
    for (final tex in [r'\APLnot{x}', r'\APLcirc{y}', r'\APLvert{z}']) {
      final r = parseLatex(tex);
      expect(r.diagnostics, isEmpty);
      expect(toLatex(r), tex);
    }
  });

  test('arrow pieces of the kernel and stmaryrd', () {
    for (final tex in [
      r'\mapstochar\rightarrow',
      r'\Mapstochar\Rightarrow',
      r'\leftarrow\mapsfromchar',
      r'\Leftarrow\Mapsfromchar',
      r'\arrownot\rightarrow',
      r'a \logof b',
      r'\HF \APLminus \pointer',
      r'\varbigtriangleup \varbigtriangledown',
    ]) {
      final r = parseLatex(tex);
      expect(r.diagnostics, isEmpty, reason: tex);
      renderLatex(tex);
    }
    // The bar takes no room of its own.
    expect(
      renderLatex(r'\mapstochar\rightarrow').width,
      closeTo(renderLatex(r'\rightarrow').width, 1e-9),
    );
  });
}
