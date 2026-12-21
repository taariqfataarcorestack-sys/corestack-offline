// Regression tests for the package gaps of the 0.1.1 sweep: unicode-math
// alphabets, colours, accents, MathJax's commands and common package
// commands (agent C), then mhchem, siunitx, mathabx and mathtools,
// derivative, interval, commath, empheq.
import 'package:test/test.dart';
import 'package:val_latex/advanced.dart';
import 'package:val_latex/src/layout/alphabets.dart';
import 'package:val_latex/val_latex.dart';

/// The parse of [formula], which must have no diagnostics.
ParseResult _clean(String formula, [ParseOptions? options]) {
  final r = parseLatex(formula, options: options ?? const ParseOptions());
  expect(r.diagnostics, isEmpty, reason: formula);
  return r;
}

/// Whether the layout of [formula] draws the glyph for [cp].
bool _draws(String formula, int cp) => renderLatex(formula).items
    .whereType<GlyphItem>()
    .any((g) => g.glyph != 0 && g.font.glyph(cp) == g.glyph);

/// The colour of the first coloured node in [r]'s dump.
String? _color(ParseResult r, String key) =>
    RegExp('$key=(#[0-9a-f]+)').firstMatch(r.dump())?[1];

void main() {
  group('unicode-math alphabets (C1, C2)', () {
    test('every \\sym… and \\math… alphabet parses', () {
      for (final name in const [
        'symup', 'symrm', 'symit', 'symbf', 'symbfup', 'symbfit', 'symsf', //
        'symsfup', 'symsfit', 'symbfsf', 'symbfsfup', 'symbfsfit', 'symtt',
        'symbb', 'symbbit', 'symcal', 'symbfcal', 'symscr', 'symbfscr',
        'symfrak', 'symbffrak', 'symnormal', 'symliteral', 'mathup',
        'mathbfup', 'mathsfup', 'mathbfsf', 'mathbfsfup', 'mathbfsfit',
        'mathbfcal', 'mathbfscr', 'mathbffrak', 'mathbbit',
      ]) {
        final r = _clean('\\$name{Ax\\alpha 1}');
        expect(toLatex(r), contains('\\$name'), reason: name);
      }
    });

    test('they pick unicode-math\'s default styles', () {
      // bold-style=TeX: \symbf is upright, Greek and digits too.
      expect(_draws(r'\symbf{x}', 0x1D431), isTrue); // 𝐱
      expect(_draws(r'\symbf{\alpha}', 0x1D6C2), isTrue); // 𝛂
      expect(_draws(r'\symbfit{x}', 0x1D499), isTrue); // 𝒙
      expect(_draws(r'\mathbfsfit{x}', 0x1D66D), isTrue); // 𝙭
      expect(_draws(r'\mathbffrak{g}', 0x1D58C), isTrue); // 𝖌
      expect(_draws(r'\symbfscr{A}', 0x1D4D0), isTrue); // 𝓐
      expect(_draws(r'\mathbbit{D}', 0x2145), isTrue); // ⅅ
      expect(_draws(r'\symup{x}', 0x78), isTrue);
      expect(variantFor('symbf', 0x3B1), MathVariant.bold);
      expect(variantFor('mathbfsf', 0x3B1), MathVariant.sansBold);
      // No non-bold sans-serif Greek: it keeps its default style.
      expect(variantFor('symsf', 0x3B1), MathVariant.italic);
      expect(variantFor('symsf', 0x61), MathVariant.sans);
      // \mathbbit has only ⅅ ⅆ ⅇ ⅈ ⅉ.
      expect(variantFor('mathbbit', 0x78), MathVariant.italic);
      expect(styledCodePoint(0x65, variantFor('mathbbit', 0x65)), 0x2147);
    });
  });

  group('typed characters (C27)', () {
    test('take unicode-math\'s classes', () {
      final dump = _clean('a⋅b·c⊥d⟂e⊧f†g‡h').dump();
      expect(dump, contains('(sym text="⋅" atom="bin")'));
      expect(dump, contains('(sym text="·" atom="bin")'));
      expect(dump, contains('(sym text="⊥" atom="ord")'));
      expect(dump, contains('(sym text="⟂" atom="rel")'));
      expect(dump, contains('(sym text="⊧" atom="rel")'));
      expect(dump, contains('(sym text="†" atom="bin")'));
      expect(dump, contains('(sym text="‡" atom="bin")'));
      expect(atomForCharacter('⨝'), AtomType.op);
      // The commands keep theirs.
      expect(mathSymbols[r'\cdotp']!.atom, AtomType.punct);
      expect(mathSymbols[r'\perp']!.atom, AtomType.rel);
    });
  });

  group('colours (C22, C23)', () {
    test('dvipsnames are case-sensitive and win over CSS', () {
      expect(_color(_clean(r'\color{Green}x'), 'color'), '#00ff00');
      expect(_color(_clean(r'\color{green}x'), 'color'), '#008000');
      expect(_color(_clean(r'\color{NavyBlue}x'), 'color'), '#0f75ff');
      expect(_color(_clean(r'\color{BrickRed}x'), 'color'), '#b80000');
      expect(dvipsColors, hasLength(68));
      expect(LatexCatalog.instance.colors, containsAll(['NavyBlue', 'teal']));
    });

    test('\\definecolor, \\colorlet and \\providecolor', () {
      final r = _clean(r'\definecolor{my}{rgb}{0.1,0.2,0.3}\color{my}x');
      expect(_color(r, 'color'), '#1a334d');
      expect(
        _color(
          _clean(r'\definecolor{a}{HTML}{FF8000}\textcolor{a}{x}'),
          'color',
        ),
        '#ff8000',
      );
      expect(
        _color(_clean(r'\definecolor{a}{named}{NavyBlue}\color{a}x'), 'color'),
        '#0f75ff',
      );
      // A definition wins over the built-in name and is local to its group.
      expect(
        _color(_clean(r'\definecolor{red}{gray}{0.5}\color{red}x'), 'color'),
        '#808080',
      );
      final scoped = parseLatex(r'{\definecolor{a}{rgb}{1,0,0}}\color{a}x');
      expect(scoped.diagnostics.single.code, 'invalidColor');
      expect(
        _color(_clean(r'\colorlet{b}{red!50}\color{b}x'), 'color'),
        '#ff8080',
      );
      expect(
        _color(_clean(r'\providecolor{red}{rgb}{0,0,1}\color{red}x'), 'color'),
        '#ff0000',
      );
      expect(
        parseLatex(r'\definecolor{a}{rgb}{2,0,0}').diagnostics.single.code,
        'invalidColor',
      );
    });

    test('xcolor expressions and models', () {
      expect(parseColor('red!30!blue'), const LatexColor(0xFF4D00B3));
      expect(parseColor('-red'), const LatexColor(0xFF00FFFF));
      // cmyk as xcolor converts it: 1 - min(1, c + k).
      expect(
        parseModelColor('cmyk', '0,1,1,0.5'),
        const LatexColor(0xFF800000),
      );
      expect(parseModelColor('rgb/cmyk', '1,0,0/0,1,1,0'), parseColor('red'));
    });

    test('\\fcolorbox[model] colours both, \\columncolor', () {
      final r = _clean(r'\fcolorbox[rgb]{1,0,0}{0,1,0}{x}');
      expect(_color(r, 'bg'), '#00ff00');
      expect(_color(r, 'border'), '#ff0000');
      final cells = _clean(
        r'\begin{array}{>{\columncolor{red}}cc} a & b \\ c & d \end{array}',
      ).dump();
      expect('cellcolor color=#ff0000'.allMatches(cells), hasLength(2));
    });
  });

  group('accents (C13, C16)', () {
    test('\\widetriangle, \\widebar, \\widering', () {
      final triangle = renderLatex(r'\widetriangle{ABC}');
      expect(triangle.items.whereType<LineItem>(), hasLength(3));
      expect(_clean(r'\widebar{AB}').dump(), contains('accent'));
      expect(_clean(r'\widering{[0,1]}').dump(), contains('⏜'));
    });

    test('harpoon\'s harps', () {
      for (final (name, char, under) in const [
        (r'\overrightharp', '⇀', false),
        (r'\overleftharp', '↼', false),
        (r'\overrightharpdown', '⇁', false),
        (r'\overleftharpdown', '↽', false),
        (r'\underrightharp', '⇀', true),
        (r'\underleftharp', '↼', true),
        (r'\underrightharpdown', '⇁', true),
        (r'\underleftharpdown', '↽', true),
      ]) {
        final info = accents[name]!;
        expect((info.accent, info.stretchy, info.under), (char, true, under));
        expect(renderLatex('$name{AB}').items, isNotEmpty);
      }
    });
  });

  group('package leftovers (C15)', () {
    test('bm, bbm, wasysym, amssymb', () {
      expect(
        _clean(r'\bmdefine\balpha{\alpha}\balpha').dump(),
        contains('font="boldsymbol"'),
      );
      expect(
        _clean(r'\DeclareBoldMathCommand[bold]{\bA}{A}\bA').dump(),
        contains('font="boldsymbol"'),
      );
      expect(_clean(r'\mathbbmss{R}\mathbbmtt{N}').dump(), contains('mathbb'));
      expect(mathSymbols[r'\varint']!.text, '∫');
      expect(mathSymbols[r'\dasharrow']!.atom, AtomType.rel);
    });

    test('\\vv*, \\sfrac and \\nicefrac options', () {
      final vv = _clean(r'\vv*{e}{r}').dump();
      expect(vv, contains('accent'));
      expect(vv, contains('sub:'));
      expect(_clean(r'\sfrac[x]{1}[:]{2}').dump(), contains('text=":"'));
      final nice = _clean(r'\nicefrac[\mathbf]{1}{2}').dump();
      expect('font="mathbf"'.allMatches(nice), hasLength(2));
    });
  });

  group('MathJax (C24)', () {
    test('\\bbox', () {
      final r = _clean(r'\bbox[yellow,5px,border:2px solid red]{x}');
      expect(_color(r, 'bg'), '#ffff00');
      expect(_color(r, 'border'), '#ff0000');
      expect(r.dump(), contains('notation="box"'));
      expect(toLatex(r), startsWith(r'\bbox['));
    });

    test('\\unicode, \\require, \\setOptions', () {
      for (final tex in [
        r'\unicode{x263A}',
        r'\unicode{9786}',
        r'\unicode[Arial]{0x263A}',
      ]) {
        expect(_clean(tex).dump(), contains('☺'), reason: tex);
      }
      expect(parseLatex(r'\unicode{xyz}').hasErrors, isTrue);
      expect(
        _clean(r'\require{cancel}\setOptions[ams]{a=1}x').dump(),
        isNot(contains('cancel')),
      );
    });

    test('\\centerOver, \\stackbin, \\Ketbra, \\toggle, tips, \\Space', () {
      expect(_clean(r'\centerOver{=}{/}').dump(), contains('atom="rel"'));
      expect(_clean(r'\stackbin{a}{+}').dump(), contains('atom="bin"'));
      expect(_clean(r'\Ketbra{a}{b}').dump(), contains('middle'));
      final toggle = _clean(r'\toggle{a}{b}\endtoggle').dump();
      expect(toggle, contains('"a"'));
      expect(toggle, isNot(contains('"b"')));
      // Unended, inside a group.
      _clean(r'{\toggle{a}{b}}');
      expect(
        _clean(r'\mathtip{x}{y}\texttip{x}{tip}').dump(),
        isNot(contains('"y"')),
      );
      _clean(r'\Space{1em}{1em}{0pt}{\scr A}{\bbFont R}\upomicron');
    });
  });

  group('mismath (C26)', () {
    test('\\E, \\floor, the area functions', () {
      expect(_clean(r'\E[X]').dump(), contains('E'));
      expect(_clean(r'\floor{x}').dump(), contains('⌊'));
      for (final f in const ['arsinh', 'arcosh', 'artanh']) {
        expect(toLatex(_clean('\\$f x')), contains('{$f}'), reason: f);
      }
    });
  });

  group('mhchem (C18–C21)', _mhchemTests);
  group('siunitx (C3–C8, C29)', _siunitxTests);
  group('mathabx (C17)', _mathabxTests);
  group(
    'mathtools, derivative, interval, commath, empheq (C9–C12, C14, C25)',
    _mathtoolsTests,
  );
}

// ---------------------------------------------------------------------------

void _mhchemTests() {
  /// Parses [tex], expecting no errors, and lays it out.
  ParseResult ok(String tex) {
    final r = parseLatex(tex, options: const ParseOptions(displayMode: true));
    expect(r.diagnostics, isEmpty, reason: tex);
    layoutFormula(r);
    return r;
  }

  group('mhchem', () {
    test('C18: the arguments of \\frac are formulas', () {
      expect(
        ceToTex(r'K_a=\frac{[H+][A-]}{[HA]}'),
        r'\mathrm{K}_{a}{=}\frac{\lbrack \mathrm{H}^{+}\rbrack '
        r'\lbrack \mathrm{A}^{-}\rbrack }{\lbrack \mathrm{HA}\rbrack }',
      );
      expect(
        ceToTex(r'\frac{[Hg^2+][Hg]}{[Hg2^2+]}'),
        contains(r'{\lbrack \mathrm{Hg}_{2}^{2+}\rbrack }'),
      );
      ok(r'\ce{K_a=\frac{[H+][A-]}{[HA]}}');
      // Other commands keep their arguments as written.
      expect(ceToTex(r'\text{a b}'), r'\text{a b}');
    });

    test('C19: \\pu powers, fractions and exponents', () {
      expect(puToTex('123 kJ mol-1'), r'123\,\mathrm{kJ}\,\mathrm{mol}^{-1}');
      expect(
        puToTex('123 kJ*mol-1'),
        r'123\,\mathrm{kJ}\cdot \mathrm{mol}^{-1}',
      );
      expect(puToTex('1.2 mol L-1'), r'1.2\,\mathrm{mol}\,\mathrm{L}^{-1}');
      expect(puToTex('1.2 mm2'), r'1.2\,\mathrm{mm}^{2}');
      expect(
        puToTex('75.3 J // mol K'),
        r'75.3\,\frac{\mathrm{J}}{\mathrm{mol}\,\mathrm{K}}',
      );
      expect(puToTex('1.2x10^3 kJ'), r'1.2\times 10^{3}\,\mathrm{kJ}');
      expect(puToTex('1.2×10^3 kJ'), r'1.2\times 10^{3}\,\mathrm{kJ}');
      expect(puToTex('1.2E3 kJ'), r'1.2\times 10^{3}\,\mathrm{kJ}');
      expect(puToTex('1.2e3 kJ'), r'1.2\cdot 10^{3}\,\mathrm{kJ}');
      expect(puToTex('1.2*10^3 m'), r'1.2\cdot 10^{3}\,\mathrm{m}');
      ok(r'\pu{123 kJ//mol}');
    });

    test('C20: an unbraced negative pre-subscript', () {
      expect(ceToTex('^0_-1e'), r'{}^{0}_{-1}\mathrm{e}');
      expect(ceToTex('^{0}_{-1}e'), r'{}^{0}_{-1}\mathrm{e}');
      ok(r'\ce{^{14}_{6}C -> ^{14}_{7}N + ^0_-1e}');
      // A plain subscript is unchanged, and `-` after one is a charge.
      expect(ceToTex('H2O'), r'\mathrm{H}_{2}\mathrm{O}');
      expect(ceToTex('Cl-'), r'\mathrm{Cl}^{-}');
    });

    test('C21: precipitate and gas in parentheses', () {
      expect(ceToTex('BaSO4 (v)'), r'\mathrm{BaSO}_{4} \downarrow');
      expect(ceToTex('CO2 (^)'), r'\mathrm{CO}_{2} \uparrow');
      // States of matter stay states.
      expect(ceToTex('NaCl(s)'), r'\mathrm{NaCl}(\mathrm{s})');
    });

    test('C21: amounts', () {
      expect(
        ceToTex('n/2 H2O'),
        r'\frac{\mathrm{n}}{2} \mathrm{H}_{2}\mathrm{O}',
      );
      expect(ceToTex('1/2 O2'), r'\frac{1}{2} \mathrm{O}_{2}');
      expect(ceToTex('(1/2) H2O'), r'(1/2) \mathrm{H}_{2}\mathrm{O}');
      expect(
        ceToTex('(n-1)H2O'),
        r'(\mathrm{n}\text{-}1)\,\mathrm{H}_{2}\mathrm{O}',
      );
      ok(r'\ce{n/2 H2O + (n-1)H2O}');
    });

    test('C21: Kröger–Vink notation', () {
      expect(ceToTex('Li^x_{Li}'), r'\mathrm{Li}^{\times}_{Li}');
      expect(ceToTex('V_{O}^{..}'), r'\mathrm{V}_{O}^{\bullet \bullet}');
      expect(ceToTex('M^{..}_i'), r'\mathrm{M}^{\bullet \bullet}_{i}');
      expect(ceToTex('Mg^._{Li}'), r'\mathrm{Mg}^{\bullet}_{Li}');
      expect(ceToTex("O''_{i,x}"), r'\mathrm{O}^{\prime \prime}_{i,x}');
      expect(ceToTex(r"$V$^{4'}_{Zr,x}"), r'V^{4\prime }_{Zr,x}');
      ok(r"\ce{Li^x_{Li,1-2x}Mg^._{Li,x}$V$'_{Cl,x}Cl^x_{Cl}}");
    });

    test('C21: a count after an oxidation state follows it', () {
      expect(
        ceToTex('Fe^{III}2O3'),
        r'\mathrm{Fe}^{\mathrm{III}}{}_{2}\mathrm{O}_{3}',
      );
      // A charge written after the count still stacks with it.
      expect(ceToTex('Cr2O7^2-'), r'\mathrm{Cr}_{2}\mathrm{O}_{7}^{2-}');
      expect(ceToTex('Hg2^2+'), r'\mathrm{Hg}_{2}^{2+}');
    });

    test('C21: \\ce splits at alignment tabs and line breaks', () {
      final r = ok(r'\begin{aligned}\ce{A &-> B}\\\ce{C &<=> D}\end{aligned}');
      expect(r.dump(), isNot(contains('error')));
      ok(r'\begin{aligned}\cesplit{{&}{&}}{C &-> D}\end{aligned}');
      // A tab between a group and math.
      ok(r'\begin{array}{cc}\ce{{A}&$B$}\end{array}');
    });

    test('C21: compatibility commands and helper arrows', () {
      ok(r'\cee{H2O} \cf{SO4^2-} \cf[x]{Na+} \mhchemoptions{layout=stacked}');
      expect(
        toLatex(parseLatex(r'\cee{H2O}')),
        toLatex(parseLatex(r'\ce{H2O}')),
      );
      for (final name in [
        r'\longrightleftharpoons',
        r'\longRightleftharpoons',
        r'\longLeftrightharpoons',
        r'\longleftrightarrows',
        r'\tripledash',
      ]) {
        ok('A $name B');
      }
      ok(r'A \xRightleftharpoons[below]{above} B \xLeftrightharpoons{x} C');
      for (final name in [
        r'\cee',
        r'\cf',
        r'\cesplit',
        r'\mhchemoptions',
        r'\longrightleftharpoons',
        r'\xRightleftharpoons',
        r'\tripledash',
      ]) {
        expect(
          LatexCatalog.instance.extension(LatexExtension.mhchem),
          contains(name),
        );
      }
    });

    test('streaming \\ce input never fails', () {
      const full = r'\ce{K_a=\frac{[H+][A-]}{[HA]} &-> ^0_-1e + Fe^{III}2O3}';
      for (var i = 1; i <= full.length; i++) {
        final r = parseLatex(full.substring(0, i));
        layoutFormula(r);
      }
    });
  });
}

/// The TeX a formula expands to, as `toLatex` writes it back.
String tex(String formula, {ParseOptions options = const ParseOptions()}) {
  final r = parseLatex(formula, options: options);
  expect(r.hasErrors, isFalse, reason: '$formula: ${r.diagnostics}');
  return toLatex(r);
}

void _siunitxTests() {
  group('siunitx: \\sisetup (C3)', () {
    test('applies to later commands of the formula', () {
      expect(
        tex(r'\sisetup{group-separator={,}} \num{12345}'),
        r'{12\mathord{,}345}',
      );
      // A command's own options still win.
      expect(
        tex(r'\sisetup{group-separator={,}} \num[group-digits=none]{12345}'),
        '{12345}',
      );
    });

    test('ends with its group and with the formula', () {
      expect(
        tex(r'{\sisetup{round-mode=places}\num{1.2345}} \num{1.2345}'),
        '{{1.23}}{1.2345}',
      );
      final table = newMacroTable();
      parseLatex(r'\sisetup{round-mode=places}', macros: table);
      expect(toLatex(parseLatex(r'\num{1.2345}', macros: table)), '{1.2345}');
      expect(tex(r'\num{1.2345}'), '{1.2345}');
    });

    test('persists across formulas sharing a global group', () {
      final table = newMacroTable();
      const o = ParseOptions(globalGroup: true);
      parseLatex(r'\sisetup{round-mode=places}', macros: table, options: o);
      expect(
        toLatex(parseLatex(r'\num{1.2345}', macros: table, options: o)),
        '{1.23}',
      );
    });
  });

  group('siunitx: declarations (C4)', () {
    test(r'\DeclareSIUnit', () {
      expect(
        tex(r'\DeclareSIUnit\furlong{fur} \qty{3}{\furlong\per\second}'),
        r'{3\,\mathrm{fur}\,\mathrm{s}^{-1}}',
      );
      expect(
        tex(
          r'\DeclareSIUnit[per-mode=symbol]\mps{\metre\per\second}'
          r'\qty{3}{\mps}',
        ),
        r'{3\,\mathrm{m}/\mathrm{s}}',
      );
    });

    test(r'\DeclareSIPrefix, \DeclareSIQualifier, \DeclareSIPower', () {
      expect(
        tex(r'\DeclareSIPrefix\kilofoo{kf}{3}\unit{\kilofoo\metre}'),
        r'{\mathrm{kfm}}',
      );
      expect(
        tex(r'\DeclareSIQualifier\polymer{pol}\unit{\gram\polymer}'),
        r'{\mathrm{g}_{\mathrm{pol}}}',
      );
      expect(
        tex(
          r'\DeclareSIPower\quartic\tothefourth{4}'
          r'\unit{\quartic\metre} \unit{\metre\tothefourth}',
        ),
        r'{\mathrm{m}^{4}}{\mathrm{m}^{4}}',
      );
    });
  });

  group('siunitx: commands (C5)', () {
    test('complex numbers', () {
      expect(tex(r'\complexnum{1+2i}'), r'{1+2\mathrm{i}}');
      expect(tex(r'\complexnum{1-i}'), r'{1-\mathrm{i}}');
      expect(tex(r'\complexnum{1:30}'), r'{1\angle30\text{°}}');
      expect(tex(r'\complexqty{1+2i}{\ohm}'), r'{(1+2\mathrm{i})\,\mathrm{Ω}}');
    });

    test('products', () {
      expect(tex(r'\numproduct{1 x 2 x 3}'), r'{1\times2\times3}');
      expect(
        tex(r'\qtyproduct{1 x 2}{\metre}'),
        r'{1\,\mathrm{m}\times2\,\mathrm{m}}',
      );
      expect(
        tex(r'\qtyproduct[product-units=power]{1 x 2}{\metre}'),
        r'{1\times2\,\mathrm{m}^{2}}',
      );
    });

    test(r'\tablenum, \duration, \of, \highlight', () {
      expect(tex(r'\tablenum{1.234}'), '{1.234}');
      expect(
        tex(r'\duration{1;2;3}'),
        r'{1\,\mathrm{h}\ 2\,\mathrm{min}\ 3\,\mathrm{s}}',
      );
      expect(
        tex(r'\unit{\gram\of{polymer}}'),
        r'{\mathrm{g}_{\mathrm{polymer}}}',
      );
      expect(tex(r'\unit{\highlight{red}\metre}'), contains(r'\textcolor'));
    });
  });

  group('siunitx: options (C6)', () {
    test('numbers', () {
      for (final (input, out) in [
        (r'\num{3+-0.2}', '{3.0(2)}'),
        (r'\num{+5}', '{5}'),
        (r'\num[retain-explicit-plus]{+5}', '{+5}'),
        (r'\num{.5}', '{0.5}'),
        (r'\num[print-unity-mantissa=false]{1e3}', '{10^{3}}'),
        (r'\num[round-mode=places,round-precision=2]{3.14159}', '{3.14}'),
        (r'\num[round-mode=places,round-precision=3]{2.5}', '{2.500}'),
        (
          r'\num[round-mode=places,round-pad=false,round-precision=3]{2.5}',
          '{2.5}',
        ),
        (r'\num[round-mode=figures,round-precision=3]{1.23456}', '{1.23}'),
        (
          r'\num[round-mode=places,round-minimum=0.01]{0.0001}',
          r'{\mathord{<}0.01}',
        ),
        (r'\num[round-mode=uncertainty]{1.2345(678)}', '{1.235(68)}'),
        (
          r'\num[uncertainty-mode=separate]{1.2(3)e4}',
          r'{(1.2\pm0.3)\times10^{4}}',
        ),
        (r'\num[separate-uncertainty]{1.2(3)}', r'{1.2\pm0.3}'),
        (r'\num[exponent-mode=scientific]{12345}', r'{1.2345\times10^{4}}'),
        (r'\num[exponent-product=\cdot]{2e5}', r'{2\cdot10^{5}}'),
        (r'\num[output-decimal-marker={,}]{1.5}', r'{1\mathord{,}5}'),
        (r'\num{1,5}', '{1.5}'),
        (r'\num[group-digits=none]{1234567}', '{1234567}'),
        (r'\num[group-minimum-digits=4]{1234}', r'{1\,234}'),
        (r'\num[drop-zero-decimal]{2.00}', '{2}'),
        (r'\num[minimum-integer-digits=3]{5}', '{005}'),
        (r'\num[bracket-negative-numbers]{-5}', '{(5)}'),
      ]) {
        expect(tex(input), out, reason: input);
      }
    });

    test('units and quantities', () {
      for (final (input, out) in [
        (
          r'\unit[per-mode=symbol]{\joule\per\mole\per\kelvin}',
          r'{\mathrm{J}/(\mathrm{mol}\,\mathrm{K})}',
        ),
        (
          r'\unit[per-mode=fraction]{\metre\per\second}',
          r'{\frac{\mathrm{m}}{\mathrm{s}}}',
        ),
        (
          r'\unit[sticky-per]{\joule\per\mole\kelvin}',
          r'{\mathrm{J}\,\mathrm{mol}^{-1}\,\mathrm{K}^{-1}}',
        ),
        (
          r'\unit[qualifier-mode=bracket]{\gram\of{polymer}}',
          r'{\mathrm{g}(\mathrm{polymer})}',
        ),
        (
          r'\unit[power-half-as-sqrt]{\hertz\tothe{0.5}}',
          r'{\sqrt{\mathrm{Hz}}}',
        ),
        (
          r'\qty[inter-unit-product=\cdot]{3}{\newton\metre}',
          r'{3\,\mathrm{N}\cdot\mathrm{m}}',
        ),
        (r'\qty[number-unit-product=\;]{3}{\metre}', r'{3\;\mathrm{m}}'),
        (
          r'\qty[separate-uncertainty]{1.2(3)}{\metre}',
          r'{(1.2\pm0.3)\,\mathrm{m}}',
        ),
        (r'\qty{45}{\degree}', r'{45\mathrm{°}}'),
      ]) {
        expect(tex(input), out, reason: input);
      }
    });

    test('lists, ranges and angles', () {
      for (final (input, out) in [
        (r'\numlist{1;2;3}', r'{1\text{, }2\text{ and }3}'),
        (
          r'\numlist[list-final-separator={, and }]{1;2;3}',
          r'{1\text{, }2\text{, and }3}',
        ),
        (
          r'\qtylist[list-units=brackets]{1;2;3}{\metre}',
          r'{(1\text{, }2\text{ and }3)\,\mathrm{m}}',
        ),
        (
          r'\qtyrange[range-units=single,range-phrase=--]{1}{10}{\metre}',
          r'{1\text{–}10\,\mathrm{m}}',
        ),
        (r'\ang[angle-mode=arc]{12.5}', r'{12\text{°}30\text{′}}'),
        (r'\ang[angle-mode=decimal]{12;30}', r'{12.5\text{°}}'),
        (
          r'\ang[angle-symbol-over-decimal]{12.5}',
          r'{12\mathrlap{.}\text{°}5}',
        ),
      ]) {
        expect(tex(input), out, reason: input);
      }
    });
  });

  test(r'\qty{5}{\text{apples}} (C7)', () {
    expect(tex(r'\qty{5}{\text{apples}}'), r'{5\,\text{apples}}');
  });

  test('every siunitx unit and prefix (C8)', () {
    for (final name in [
      r'\barn', r'\knot', r'\nauticalmile', r'\elementarycharge', //
      r'\bohr', r'\clight', r'\electronmass', r'\hartree', r'\planckbar',
      r'\angstrom', r'\bar', r'\mmHg', r'\atomicmassunit', r'\celsius',
      r'\kilogram', r'\candela', r'\katal', r'\quetta', r'\ronto',
    ]) {
      final out = unitToTex(name);
      expect(out.contains(name), isFalse, reason: '$name: $out');
    }
  });

  test(r'\qty with brackets is physics'
      "' \\qty without physics (C29)", () {
    expect(tex(r'\qty(\frac{a}{b})'), r'\left({\frac{a}{b}}\right)');
    expect(tex(r'\qty[x]'), r'\left[{x}\right]');
    expect(tex(r'\qty|z|'), r'\left|{z}\right|');
    expect(tex(r'\qty\big(x)'), r'\bigl({x}\bigr)');
    // siunitx's own optional argument still works.
    expect(
      tex(r'\qty[per-mode=symbol]{3}{\metre\per\second}'),
      r'{3\,\mathrm{m}/\mathrm{s}}',
    );
  });

  test('half-typed siunitx input does not fail', () {
    for (final s in [
      r'\sisetup{',
      r'\qty[',
      r'\qty[per-mode=',
      r'\DeclareSIUnit\foo{',
      r'\qty{5}{\kilo\met',
      r'\complexnum{1+',
    ]) {
      expect(() => layoutFormula(parseLatex(s)), returnsNormally, reason: s);
    }
  });
}

/// mathabx's symbols (mathabx.dcl), with the class the package declares.
const _symbols = [
  r'\Sun', r'\Mercury', r'\Venus', r'\varEarth', r'\Mars', r'\Jupiter', //
  r'\Saturn', r'\Uranus', r'\Neptune', r'\Pluto', r'\Aries', r'\Taurus',
  r'\Gemini', r'\Leo', r'\Libra', r'\Scorpio', r'\asterisk', r'\truc',
  r'\bigvarstar', r'\circplus', r'\dotdiv', r'\divdot', r'\sqbullet',
  r'\smalltriangleup', r'\smalltriangledown', r'\blacktriangleup',
  r'\sqdoublecap', r'\sqdoublecup', r'\oasterisk', r'\obackslash', r'\ovoid',
  r'\boxasterisk', r'\boxbackslash', r'\boxvoid', r'\divides',
  r'\notdivides', r'\notequiv', r'\notasymp', r'\topdoteq', r'\botdoteq',
  r'\dotseq', r'\corresponds', r'\varleq', r'\vargeq', r'\llcurly',
  r'\ggcurly', r'\barin', r'\ownsbar', r'\varnotin', r'\notowner',
  r'\varnotowner', r'\leftleftharpoons', r'\rightrightharpoons',
  r'\upupharpoons', r'\downdownharpoons', r'\leftbarharpoon',
  r'\rightbarharpoon', r'\dlsh', r'\drsh', r'\hash', r'\varhash', r'\second',
  r'\third', r'\vvvert', r'\ldbrack', r'\rdbrack',
];

const _hebrew = [
  r'\gimmel', r'\vav', r'\zayin', r'\het', r'\tet', r'\yod', r'\kaf', //
  r'\finalkaf', r'\lamed', r'\mem', r'\finalmem', r'\nun', r'\finalnun',
  r'\samekh', r'\ayin', r'\finalpe', r'\tzadik', r'\finaltzadik', r'\qof',
  r'\resh', r'\shin', r'\tav',
];

void _mathabxTests() {
  final symbols = LatexCatalog.instance.symbols;

  test('mathabx symbols have their character and class', () {
    expect(symbols[r'\Sun'], ('☉', AtomType.ord));
    expect(symbols[r'\divdot'], ('⨪', AtomType.bin));
    expect(symbols[r'\notdivides'], ('∤', AtomType.rel));
    expect(symbols[r'\leftleftharpoons'], ('⥢', AtomType.rel));
    expect(symbols[r'\ldbrack'], ('⟦', AtomType.open));
    expect(symbols[r'\rdbrack'], ('⟧', AtomType.close));
    expect(symbols[r'\second'], ('″', AtomType.ord));
    expect(symbols[r'\ayin'], ('ע', AtomType.ord));
    // Names other packages give a meaning keep it.
    expect(symbols[r'\leq'], ('≤', AtomType.rel));
    expect(symbols[r'\bigstar']?.$2, AtomType.ord);
  });

  test('every mathabx symbol parses and has a glyph', () {
    for (final name in [..._symbols, ..._hebrew]) {
      expect(symbols.containsKey(name), isTrue, reason: name);
      final r = parseLatex('a$name b');
      expect(r.diagnostics, isEmpty, reason: name);
      final layout = renderLatex(
        name,
        layoutOptions: const LayoutOptions(missingGlyphs: MissingGlyphs.box),
      );
      // ♁ is in STIX Two Math, past the range the engine takes from it.
      if (name == r'\varEarth') continue;
      expect(layout.items.whereType<PathItem>(), isEmpty, reason: name);
      if (_hebrew.contains(name) && name != r'\gimmel') {
        // Letters of another script: set as text.
        expect(layout.items.whereType<TextItem>(), isNotEmpty, reason: name);
      } else {
        expect(layout.items.whereType<GlyphItem>(), isNotEmpty, reason: name);
      }
    }
  });

  test('mathabx accents', () {
    for (final tex in [
      r'\overRightarrow{AB}',
      r'\overLeftarrow{AB}',
      r'\overLeftRightarrow{AB}',
      r'\underRightarrow{AB}',
      r'\underLeftarrow{AB}',
      r'\underLeftRightarrow{AB}',
      r'\widearrow{AB}',
      r'\widedot{AB}',
      r'\wideddot{AB}',
      r'\widedddot{AB}',
      r'\wideddddot{AB}',
    ]) {
      final r = parseLatex(tex);
      expect(r.diagnostics, isEmpty, reason: tex);
      final layout = renderLatex(tex);
      expect(layout.items, isNotEmpty, reason: tex);
    }
    final over = parseLatex(r'\overLeftRightarrow{AB}').dump();
    expect(over, contains('⇔'));
  });
}

const _physics = ParseOptions(
  extensions: {...LatexExtension.defaults, LatexExtension.physics},
);

String _tex(String s, [ParseOptions options = const ParseOptions()]) =>
    toLatex(parseLatex(s, options: options));

/// One example per command or environment added (mathtools, derivative,
/// interval, commath, empheq, extpfeil, mleftright).
const _examples = [
  r'\begin{psmallmatrix} a & b \\ c & d \end{psmallmatrix}'
      r' \begin{bsmallmatrix*}[r] a & -b \end{bsmallmatrix*}'
      r' \begin{Bsmallmatrix} a \end{Bsmallmatrix}'
      r' \begin{vsmallmatrix*}[l] a \end{vsmallmatrix*}'
      r' \begin{Vsmallmatrix} a \end{Vsmallmatrix}',
  r'\begin{psmallmatrix*} a \end{psmallmatrix*}'
      r' \begin{bsmallmatrix} a \end{bsmallmatrix}'
      r' \begin{Bsmallmatrix*} a \end{Bsmallmatrix*}'
      r' \begin{vsmallmatrix} a \end{vsmallmatrix}'
      r' \begin{Vsmallmatrix*}[r] a \end{Vsmallmatrix*}',
  r'\begin{lgathered}[t] x = 1 \\ y + y = 2 \end{lgathered}'
      r' \begin{rgathered} x \\ yy \end{rgathered}',
  r'\overbracket[1pt][4pt]{abc} \underbracket[2pt]{xy}_{z}'
      r' \LaTeXunderbrace{x}_{a} \LaTeXoverbrace{y}^{b}',
  r'a \nuparrow b \ndownarrow c \textllap{x} \textrlap{y} \textclap{z}',
  r'\newgathered{sg}{*\quad\hfil}{\hfil}{} \begin{sg} x \\ y \end{sg}',
  r'\renewgathered{gathered}{\hfil}{}{} \begin{gathered} a \\ bb \end{gathered}',
  r'\newcases{mc}{\quad}{$\displaystyle##$\hfil}{##\hfil}{\lbrace}{.}'
      r' \begin{mc} 1 & if $x>0$ \\ 0 & otherwise \end{mc}',
  r'\renewcases{rc}{\quad}{$##$\hfil}{$##$\hfil}{.}{\rbrace}'
      r' \begin{rc} a & b \end{rc}',
  r'\begin{align} a &= b \MTFlushSpaceAbove c &= d \MTFlushSpaceBelow'
      r' e &= f \end{align}',
  r'\reDeclarePairedDelimiterInnerWrapper\abs{star}{#1#2#3} x',
  r'\Newextarrow{\xfoo}{5,10}{0x2192} \xfoo[b]{a}'
      r' \newextarrow{\xbar}{5599}{\relbar\relbar\rightarrow} \xbar{a}',
  r'\odv{f}{x} \pdv{f}{x,y} \mdv{\phi}{t} \fdv{F}{g} \adv{y}{x}'
      r' \jdv{f,g}{x,y}',
  r'\pdv[order={2,1}]{f}{x,y} \pdv*{f}{x} \pdv{f}/{x} \pdv{f}!{x,y}'
      r' \pdv{f}/!{x,y} \odv{y}{x}_{x=0}^{1}',
  r'\odif{x,y} \odif*{x,y} \pdif{x} \mdif{t} \fdif{f} \adif{E}'
      r' \slashfrac{a}{b} \slashfrac[big]{a}{b}',
  r'\interval{a}{b} \interval[open]{a}{b} \ointerval{0}{1}'
      r' \linterval{0}{1} \rinterval[scaled]{0}{\frac12}'
      r' \intervalconfig{soft open fences} \interval[open left]{a}{b}',
  r'\md{f}{3}{x}{2}{y}{1} \tmd{f}{2}{x}{}{y}{} \dmd{f}{2}{x}{}{y}{}'
      r' \sVert[2] \abs[1]{x} \norm[2]{v} \eval[3]{x} \del[4]{x}'
      r' \sbr[0]{x} \cbr[1]{x} \intoc[2]{a,b}',
  r'\empheqlbrace \empheqrbrace \empheqbiglfloor \empheqbigrceil'
      r' \empheqlparen \empheqrVert \empheqset{box=\fbox} x',
  r'\begin{empheq}[box=\fbox]{alignat=2} a &= b & c &= d \end{empheq}',
  r'\begin{empheq}[left=\empheqlfloor, right=\empheqrceil]{align}'
      r' a &= b \end{empheq}',
  r'\mleftright \left( x \right) \mleftrightrestoredefault \left( y \right)',
];

void _mathtoolsTests() {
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

  group('C9 mathtools small matrices', () {
    test('fenced, script style, starred with an alignment', () {
      final r = parseLatex(
        r'\begin{bsmallmatrix*}[r] a & -b \end{bsmallmatrix*}',
      );
      expect(r.dump(), contains('left="[" right="]" style="script"'));
      expect(r.dump(), contains('cols="r"'));
      expect(
        _tex(r'\begin{Vsmallmatrix} a \end{Vsmallmatrix}'),
        r'\begin{Vsmallmatrix} a\end{Vsmallmatrix}',
      );
    });
  });

  group('C10 mathtools', () {
    test('\\overbracket reads its rule and height options', () {
      expect(_tex(r'\overbracket[2pt][5pt]{abc}'), r'\overbracket{abc}');
      expect(_tex(r'\underbracket[1pt]{x}_a'), r'\underbracket{x}_{a}');
    });

    test('lgathered and rgathered align their lines', () {
      expect(
        parseLatex(r'\begin{lgathered}[t] a \\ bb \end{lgathered}').dump(),
        contains('cols="l"'),
      );
      expect(
        parseLatex(r'\begin{rgathered} a \\ bb \end{rgathered}').dump(),
        contains('cols="r"'),
      );
    });

    test('\\newgathered and \\newcases define environments', () {
      expect(
        _tex(
          r'\newgathered{sg}{*\quad\hfil}{\hfil}{} \begin{sg} x \\ y \end{sg}',
        ),
        r'\begin{gathered} \text{*\quad}x \\ \text{*\quad}y\end{gathered}',
      );
      expect(
        _tex(r'\newgathered{lg}{}{\hfil}{} \begin{lg} x \\ y \end{lg}'),
        r'\begin{lgathered} x \\ y\end{lgathered}',
      );
      expect(
        _tex(
          r'\newcases{mc}{\quad}{$\displaystyle##$\hfil}{##\hfil}{\lbrace}{.}'
          r'\begin{mc} 1 & if $x>0$ \\ 0 & otherwise \end{mc}',
        ),
        r'\left\{\begin{array}{@{}l@{\text{\quad}}l@{}} {\displaystyle 1} & '
        r'\text{if $x>0$} \\ {\displaystyle 0} & \text{otherwise}\end{array}'
        r'\right.',
      );
      // Scoped to the group, as \newenvironment is.
      expect(
        parseLatex(r'{\newgathered{sg}{}{}{}} \begin{sg} x \end{sg}').hasErrors,
        isTrue,
      );
    });

    test('negated vertical arrows and text laps', () {
      expect(
        _tex(r'\nuparrow \ndownarrow'),
        r'\mathrel{\centernot{\uparrow}}\mathrel{\centernot{\downarrow}}',
      );
      expect(_tex(r'\textclap{x}'), r'\clap{x}');
    });

    test('extpfeil arrows reuse the extensible arrow drawn', () {
      expect(
        _tex(r'\Newextarrow{\xfoo}{5,10}{0x2192}\xfoo[b]{a}'),
        r'\xrightarrow[b]{a}',
      );
      expect(
        _tex(
          r'\newextarrow{\xmt}{0599}{{\mapstochar\relbar}\relbar\rightarrow}'
          r'\xmt{a}',
        ),
        r'\xmapsto{a}',
      );
      expect(
        _tex(r'\Newextarrow{\xs}{5,10}{0x263A}\xs{a}'),
        r'\mathrel{\overset{a}{\underset{}{☺}}}',
      );
    });
  });

  group('C11 derivative', () {
    test('partial derivatives: variable lists and orders', () {
      for (final (input, output) in const [
        (r'\pdv{f}{x,y}', r'\partial^{2}f}{\partial x\mathop{}\!\partial y}'),
        (
          r'\pdv[order={2,1}]{f}{x,y}',
          r'\partial^{3}f}{\partial x^{2}\mathop{}\!\partial y}',
        ),
        (
          r'\pdv[order={2,3}]{f}{x,y,z}',
          r'\partial^{6}f}{\partial x^{2}\mathop{}\!\partial y^{3}'
              r'\mathop{}\!\partial z}',
        ),
        // The package's own examples of the mixed order.
        (r'\pdv[order={\beta,a,n+2a}]{f}{x,y,z}', r'\partial^{3a+\beta+n}f'),
        (r'\pdv[n+2, \alpha]{f}{x,y,z}', r'\partial^{n+\alpha+3}f'),
        (r'\pdv[order={3/2-n/3,n/2,1/3}]{f}{x,y,z}', r'\partial^{n/6+11/6}f'),
      ]) {
        expect(_tex(input), contains(output), reason: input);
      }
    });

    test('star, slash, exclamation mark and evaluation point', () {
      expect(
        _tex(r'\pdv*{f}{x,y}'),
        r'{\frac{\partial^{2}}{\partial x\mathop{}\!\partial y}f}',
      );
      expect(
        _tex(r'\odv{f}/{x}'),
        r'{\left.{\mathrm{d}f}\middle/{\mathrm{d}x}\right.}',
      );
      expect(_tex(r'\pdv{f}!{x,y}'), r'{\partial_{x}\mathop{}\!\partial_{y}f}');
      expect(
        _tex(r'\odv{y}{x}_{x=0}'),
        r'{\left.{\frac{\mathrm{d}y}{\mathrm{d}x}}\right|_{x=0}}',
      );
      expect(
        _tex(r'\pdv{f}{x}_{0}'),
        r'{\left({\frac{\partial f}{\partial x}}\right)_{0}}',
      );
    });

    test('the other derivatives and the differentials', () {
      expect(
        _tex(r'\odv[order=2]{f}{x}'),
        r'{\frac{\mathrm{d}^{2}f}{\mathrm{d}x^{2}}}',
      );
      expect(_tex(r'\mdv{\phi}{t}'), r'{\frac{\mathrm{D}\phi}{\mathrm{D}t}}');
      expect(_tex(r'\adv{y}{x}'), r'{\frac{\Delta y}{\Delta x}}');
      expect(
        _tex(r'\jdv{f,g}{x,y}'),
        r'{\frac{\partial\left({f,g}\right)}{\partial\left({x,y}\right)}}',
      );
      expect(
        _tex(r'\odif{x,y}'),
        r'{\mathop{}\!\mathrm{d}x\mathop{}\!\mathrm{d}y}',
      );
      expect(_tex(r'\odif*{x,y}'), r'{\mathop{}\!\mathrm{d}_{x,y}}');
      expect(
        _tex(r'\pdif[order={i,j}]{x,y}'),
        r'{\mathop{}\!\partial_{x}^{i}\mathop{}\!\partial_{y}^{j}}',
      );
    });

    test('physics forms still work without the extension', () {
      expect(
        _tex(r'\pdv{f}{x}{y}'),
        r'\frac{\partial^{2}f}{\partial x\partial y}',
      );
      expect(_tex(r'\pdv{x}'), r'\frac{\partial}{\partial x}');
      expect(_tex(r'\fdv{g}'), r'\frac{\delta}{\delta g}');
      expect(_tex(r'\pdv[2]{f}{x}'), r'{\frac{\partial^{2}f}{\partial x^{2}}}');
    });

    test('with the physics extension, \\pdv is physics\'', () {
      expect(
        _tex(r'\pdv{f}{x,y}', _physics),
        r'\frac{\partial f}{\partial x,y}',
      );
      expect(
        _tex(r'\pdv*{f}{x}', _physics),
        r'\left.\partial f\middle/\partial x\right.',
      );
    });
  });

  group('C12 interval', () {
    test('fences, open ends, scaling, separator', () {
      expect(_tex(r'\interval{a}{b}'), r'\mathopen{[}a,b\mathclose{]}');
      expect(_tex(r'\interval[open]{a}{b}'), r'\mathopen{]}a,b\mathclose{[}');
      expect(_tex(r'\linterval{a}{b}'), r'\mathopen{]}a,b\mathclose{]}');
      expect(
        _tex(r'\rinterval[scaled]{a}{b}'),
        r'\mathopen{}\mathclose{\left[a,b\right[}',
      );
      expect(
        _tex(r'\interval[scaled=\big]{a}{b}'),
        r'\mathopen{\big[}a,b\mathclose{\big]}',
      );
    });

    test('\\intervalconfig applies to the rest of its group', () {
      expect(
        _tex(r'\intervalconfig{soft open fences}\interval[open]{a}{b}'),
        r'\mathopen{(}a,b\mathclose{)}',
      );
      expect(
        _tex(r'{\intervalconfig{soft open fences}}\interval[open]{a}{b}'),
        r'{}\mathopen{]}a,b\mathclose{[}',
      );
    });
  });

  group('C14 commath', () {
    test('sizes', () {
      expect(_tex(r'\abs[1]{x}'), r'\mathinner{\!\bigl|{x}\bigr|}');
      expect(_tex(r'\norm[0]{x}'), r'\mathinner{\lVert{x}\rVert}');
      expect(_tex(r'\del{x}'), r'\mathinner{\left({x}\right)}');
      expect(_tex(r'\eval[2]{x}'), r'\mathinner{{x}\Bigr|}');
      expect(_tex(r'\eval[-1]{x}'), r'\mathinner{{x}\Biggr|}');
      expect(_tex(r'\sVert[1]'), r'\mathinner{\bigr|}');
      expect(
        _tex(r'\md{f}{3}{x}{2}{y}{}'),
        r'\frac{\partial^{3}f}{\partial x^{2}\partial y}',
      );
    });

    test('without a size, physics\' \\abs and \\eval', () {
      expect(_tex(r'\abs{x}'), r'\left|{x}\right|');
      expect(_tex(r'\eval{x}_0^1'), r'\left.x\vphantom{\int}\right|_{0}^{1}');
    });
  });

  group('C25 empheq and mleftright', () {
    test('empheq takes alignat=n and floor and ceiling delimiters', () {
      expect(
        _tex(r'\begin{empheq}[box=\fbox]{alignat=2}a&=b&c&=d\end{empheq}'),
        r'\begin{empheq}[box=\fbox]{alignat=2} a & =b & c & =d\end{empheq}',
      );
      expect(
        _tex(
          r'\begin{empheq}[left=\empheqlfloor, right=\empheqrfloor]{align}'
          r'a&=b\end{empheq}',
        ),
        r'\begin{empheq}[left=\empheqlfloor, right=\empheqrfloor]{align} a & '
        r'=b\end{empheq}',
      );
    });

    test('\\mleftright makes \\left and \\right \\mleft and \\mright', () {
      expect(
        _tex(r'\mleftright \left( x \left[ y \right] \right)'),
        r'\mathopen{}\mathclose{\left(x\mathopen{}\mathclose{\left[y\right]}'
        r'\right)}',
      );
      expect(
        _tex(r'{\mleftright \left( x \right)} \left( y \right)'),
        r'{\mathopen{}\mathclose{\left(x\right)}}\left(y\right)',
      );
    });
  });
}
