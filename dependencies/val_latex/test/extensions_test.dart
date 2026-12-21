import 'package:test/test.dart';
import 'package:val_latex/advanced.dart';
import 'package:val_latex/val_latex.dart';

import 'corpus/extensions.dart';

const physics = ParseOptions(
  extensions: {...LatexExtension.defaults, LatexExtension.physics},
);

void main() {
  void corpus(List<String> formulas, ParseOptions options) {
    final failures = <String>[];
    for (final f in formulas) {
      final r = parseLatex(f, options: options);
      if (r.hasErrors) {
        failures.add('$f\n  ${r.errors.first.message}');
        continue;
      }
      layoutFormula(r);
    }
    expect(failures, isEmpty, reason: failures.join('\n'));
  }

  test('mhchem and siunitx corpus', () {
    corpus(extensionCorpus, const ParseOptions());
  });

  test('physics corpus', () {
    corpus(physicsCorpus, physics);
  });

  test('every prefix parses without errors while streaming', () {
    for (final (formulas, options) in [
      (extensionCorpus, const ParseOptions(streaming: true)),
      (physicsCorpus, physics.withStreaming(true)),
    ]) {
      for (final f in formulas) {
        for (var i = 0; i <= f.length; i++) {
          final r = parseLatex(f.substring(0, i), options: options);
          expect(r.errors, isEmpty, reason: f.substring(0, i));
        }
      }
    }
  });

  group('mhchem', () {
    test('formulas', () {
      expect(ceToTex('H2O'), r'\mathrm{H}_{2}\mathrm{O}');
      expect(ceToTex('SO4^2-'), r'\mathrm{SO}_{4}^{2-}');
      expect(ceToTex('Na+'), r'\mathrm{Na}^{+}');
      expect(ceToTex('Cl-(aq)'), r'\mathrm{Cl}^{-}(\mathrm{aq})');
      expect(ceToTex('Fe^{II}'), r'\mathrm{Fe}^{\mathrm{II}}');
      expect(ceToTex('^{14}_{6}C'), r'{}^{14}_{6}\mathrm{C}');
      expect(ceToTex('(NH4)2SO4'), r'(\mathrm{NH}_{4})_{2}\mathrm{SO}_{4}');
      expect(ceToTex('CH3-CH3'), r'\mathrm{CH}_{3}{-}\mathrm{CH}_{3}');
      expect(ceToTex('HC#CH'), r'\mathrm{HC}{\equiv}\mathrm{CH}');
      expect(
        ceToTex('CuSO4*5H2O'),
        r'\mathrm{CuSO}_{4}\cdot 5\mathrm{H}_{2}\mathrm{O}',
      );
    });

    test('equations', () {
      expect(
        ceToTex('2H2 + O2 -> 2H2O'),
        r'2\,\mathrm{H}_{2} + \mathrm{O}_{2} \xrightarrow{} '
        r'2\,\mathrm{H}_{2}\mathrm{O}',
      );
      expect(
        ceToTex(r'A ->[\Delta][cat] B'),
        r'\mathrm{A} \xrightarrow[\mathrm{cat}]{\Delta} \mathrm{B}',
      );
      expect(ceToTex('A <=> B'), contains(r'\xrightleftharpoons{}'));
      expect(ceToTex('AgCl v'), r'\mathrm{AgCl} \downarrow');
      expect(ceToTex('CO2 ^'), r'\mathrm{CO}_{2} \uparrow');
      expect(ceToTex('1/2 O2'), r'\frac{1}{2} \mathrm{O}_{2}');
    });

    test('quantities', () {
      expect(puToTex('123 kJ/mol'), r'123\,\mathrm{kJ}/\mathrm{mol}');
      expect(puToTex('1.2e3 m/s'), r'1.2\cdot 10^{3}\,\mathrm{m}/\mathrm{s}');
    });

    test('keeps the source span of the whole command', () {
      final r = parseLatex(r'x + \ce{H2O}');
      final ce = r.root.nodes.last;
      expect(ce.span.start, 4);
      expect(ce.span.end, 12);
    });
  });

  group('siunitx', () {
    test('numbers', () {
      expect(numToTex('1234'), '1234');
      expect(numToTex('12345'), r'12\,345');
      expect(numToTex('0.123456'), r'0.123\,456');
      expect(numToTex('6.022e23'), r'6.022\times 10^{23}');
      expect(numToTex('3+-0.2'), '3.0(2)');
      expect(numToTex('abc'), 'abc');
    });

    test('units', () {
      expect(
        unitToTex(r'\kilo\metre\per\second'),
        r'\mathrm{km}\,\mathrm{s}^{-1}',
      );
      expect(unitToTex(r'\square\metre'), r'\mathrm{m}^{2}');
      expect(
        unitToTex(
          r'\metre\per\second',
          options: const SiOptions(perMode: PerMode.fraction),
        ),
        r'\frac{\mathrm{m}}{\mathrm{s}}',
      );
      expect(unitToTex('km/s'), r'\mathrm{km}/\mathrm{s}');
      expect(quantityToTex('45', r'\degree'), r'45\mathrm{°}');
      expect(angleToTex('1;2;3'), r'1\text{°}2\text{′}3\text{″}');
    });
  });

  group('physics', () {
    String tex(String s) => toLatex(parseLatex(s, options: physics));

    test('is off by default; what does not clash works anyway', () {
      final r = parseLatex(r'\abs{x} \div');
      expect(r.hasErrors, isFalse);
      expect(toLatex(r), r'\left|{x}\right|\div');
      expect(tex(r'\div'), r'\boldsymbol{\nabla}\mathbin{\boldsymbol{\cdot}}');
      expect(toLatex(parseLatex(r'a \div b')), r'a\div b');
    });

    // Expected outputs follow physics.sty (v1.3) line by line.
    test('commands', () {
      for (final (input, output) in const [
        (r'\abs{x}', r'\left|{x}\right|'),
        (r'\abs*{x}', r'\left|\smash{x}\right|\vphantom{x}'),
        (r'\abs\Big{x}', r'\Bigl|{x}\Bigr|'),
        (r'\qty(\frac{a}{b})', r'\left({\frac{a}{b}}\right)'),
        (r'\qty\big[x]', r'\bigl[{x}\bigr]'),
        (
          r'\order{h^2}',
          r'\mathcal{O}\mathopen{}\mathclose{\left({h^{2}}\right)}',
        ),
        (r'\dv{f}{x}', r'\frac{\mathrm{d}f}{\mathrm{d}x}'),
        (r'\dv[2]{f}{x}', r'\frac{\mathrm{d}^{2}f}{\mathrm{d}x^{2}}'),
        (r'\dv*{f}{x}', r'\left.\mathrm{d}f\middle/\mathrm{d}x\right.'),
        (r'\pdv{f}{x}{y}', r'\frac{\partial^{2}f}{\partial x\partial y}'),
        (
          r'\expval{A}{\psi}',
          r'\vphantom{A}\left\langle{\psi}\middle|\smash{A}\middle|{\psi}'
              r'\right\rangle',
        ),
        (r'\eval{x}_0^1', r'\left.x\vphantom{\int}\right|_{0}^{1}'),
        (r'\bra{a}\ket{b}', r'\left\langle{a}\middle|{b}\right\rangle'),
        (r'\dyad{a}{b}', r'\left|{a}\middle\rangle\!\middle\langle{b}\right|'),
        (
          r'\mqty(a&b\\c&d)',
          r'\mathord{\begin{pmatrix} a & b \\ c & d\end{pmatrix}}',
        ),
        (
          r'\mqty{\imat{2}}',
          r'\mathord{\begin{matrix} 1 & 0 \\ 0 & 1\end{matrix}}',
        ),
        (
          r'\mqty(\xmat*{a}{2}{2})',
          r'\mathord{\begin{pmatrix} a_{11} & a_{12} \\ a_{21} & a_{22}'
              r'\end{pmatrix}}',
        ),
        (
          r'\sin(x)',
          r'\operatorname{sin}\mathopen{}\mathclose{\left(x\right)}',
        ),
        (
          r'\sin[2](x)',
          r'\operatorname{sin}^{2}\mathopen{}\mathclose{\left(x\right)}',
        ),
        (r'\qq{text}', r'\quad\text{text}\quad'),
        (r'\qif x', r'\quad\text{if}\quad x'),
        (r'\dd{x}', r'\mathinner{\mathrm{d}x}'),
        (
          r'\grad(f)',
          r'\boldsymbol{\nabla}\mathopen{}\mathclose{\left({f}\right)}',
        ),
        (r'\va{a}', r'\vec{\mathbf{a}}'),
        (r'a\vdot b', r'a\mathbin{\boldsymbol{\cdot}}b'),
        (r'\trace A', r'\operatorname{tr}A'),
        (r'\Tr A', r'\operatorname{Tr}A'),
        (
          r'\Re{z}',
          r'\operatorname{Re}\mathopen{}\mathclose{\left\{{z}\right\}}',
        ),
        (
          r'\vev{\phi}',
          r'\vphantom{\phi}\left\langle{0}\middle|\smash{\phi}\middle|{0}'
              r'\right\rangle',
        ),
      ]) {
        final r = parseLatex(input, options: physics);
        expect(r.diagnostics, isEmpty, reason: input);
        expect(toLatex(r), output, reason: input);
      }
    });

    test('every physics.sty command is defined', () {
      // The package's user commands (internals such as \argopen left out).
      const names = [
        'abs',
        'absolutevalue',
        'acomm',
        'acommutator',
        'acos',
        'acot',
        'acsc',
        'admat',
        'anticommutator',
        'antidiagonalmatrix',
        'arccot',
        'arccsc',
        'arcsec',
        'asec',
        'asin',
        'atan',
        'bmqty',
        'bqty',
        'Bqty',
        'bra',
        'braket',
        'comm',
        'commutator',
        'cp',
        'cross',
        'crossproduct',
        'csch',
        'curl',
        'dd',
        'derivative',
        'diagonalmatrix',
        'differential',
        'div',
        'divergence',
        'divisionsymbol',
        'dmat',
        'dotproduct',
        'dv',
        'dyad',
        'erf',
        'ev',
        'eval',
        'evaluated',
        'expectationvalue',
        'expval',
        'fderivative',
        'fdv',
        'flatfrac',
        'functionalderivative',
        'grad',
        'gradient',
        'identitymatrix',
        'imat',
        'imaginary',
        'innerproduct',
        'ip',
        'ket',
        'ketbra',
        'laplacian',
        'matrixdeterminant',
        'matrixel',
        'matrixelement',
        'matrixquantity',
        'mdet',
        'mel',
        'mqty',
        'norm',
        'op',
        'order',
        'ordersymbol',
        'outerproduct',
        'paulimatrix',
        'pb',
        'pderivative',
        'pdv',
        'partialderivative',
        'pmat',
        'pmqty',
        'Pmqty',
        'poissonbracket',
        'principalvalue',
        'pqty',
        'pv',
        'PV',
        'qall',
        'qand',
        'qas',
        'qassume',
        'qc',
        'qcc',
        'qcomma',
        'qelse',
        'qeven',
        'qfor',
        'qgiven',
        'qif',
        'qin',
        'qinteger',
        'qlet',
        'qodd',
        'qor',
        'qotherwise',
        'qq',
        'qqtext',
        'qsince',
        'qthen',
        'qty',
        'quantity',
        'qunless',
        'qusing',
        'rank',
        'real',
        'Res',
        'Residue',
        'sbmqty',
        'sech',
        'smallmatrixquantity',
        'smdet',
        'smqty',
        'sPmqty',
        'spmqty',
        'svmqty',
        'Tr',
        'Trace',
        'tr',
        'trace',
        'va',
        'var',
        'variation',
        'varE',
        'vb',
        'vdot',
        'vectorarrow',
        'vectorbold',
        'vectorunit',
        'vev',
        'vmqty',
        'vnabla',
        'vqty',
        'vu',
        'xmat',
        'xmatrix',
        'zeromatrix',
        'zmat',
      ];
      final defined = LatexCatalog.instance
          .extension(LatexExtension.physics)
          .toSet();
      expect(
        [for (final n in names) '\\$n'].where((n) => !defined.contains(n)),
        isEmpty,
      );
    });

    test('arguments keep their source spans', () {
      final r = parseLatex(r'\abs{xy}', options: physics);
      final spans = <int>[];
      void visit(MathNode n) {
        if (n is SymbolNode && n.text == 'x') spans.add(n.span.start);
        n.children.forEach(visit);
      }

      visit(r.root);
      expect(spans, [5]);
    });
  });

  test('physics options: notrig, italicdiff, arrowdel', () {
    String tex(String src, PhysicsOptions o) => toLatex(
      parseLatex(
        src,
        options: ParseOptions(
          extensions: {...LatexExtension.defaults, LatexExtension.physics},
          physics: o,
        ),
      ),
    );
    const defaults = PhysicsOptions();
    expect(tex(r'\dd{x}', defaults), contains(r'\mathrm{d}'));
    expect(
      tex(r'\dd{x}', const PhysicsOptions(italicDiff: true)),
      isNot(contains(r'\mathrm{d}')),
    );
    expect(tex(r'\grad{f}', defaults), isNot(contains(r'\vec')));
    expect(
      tex(r'\grad{f}', const PhysicsOptions(arrowDel: true)),
      contains(r'\vec'),
    );
    // trig: automatic brackets around \sin's argument; notrig: plain.
    expect(tex(r'\sin(x)', defaults), contains(r'\left('));
    expect(
      tex(r'\sin(x)', const PhysicsOptions(trig: false)),
      isNot(contains(r'\left(')),
    );
  });
}
