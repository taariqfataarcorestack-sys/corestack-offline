// Parse and layout time of formulas that use package commands (upgreek,
// unicode-math, diffcoeff, commath, physics, nccmath), compiled to native
// code, next to a typical formula. The physics entries need
// LatexExtension.physics, as in the playground's gallery.
//
//   just bench-packages
import 'dart:math' as math;

import 'package:val_latex/val_latex.dart';

const _physics = ParseOptions(
  displayMode: true,
  extensions: {...LatexExtension.defaults, LatexExtension.physics},
);
const _display = ParseOptions(displayMode: true);

final _formulas = <(String, String, ParseOptions)>[
  (
    'upright Greek',
    [
      for (final name in LatexCatalog.instance.fallbacks)
        if (RegExp(r'^\\(up|Up|mup)').hasMatch(name)) name,
    ].join(' '),
    _display,
  ),
  (r'\Bbbz', r'\Bbbz', _display),
  (
    'diffcoeff',
    r'\diff{y}{x} \; \diff[2]{y}{x} \; \diffp[2,1]{f}{x,y} \;'
        r' \diff{y}{x}[0] \; \difs{y}{x} \; \difc{y}{x} \; \diffp*{f}{x}'
        r' \; \difsp{f}{x} \; \difcp{f}{x} \; \diffr{y}{x} \; \dl{x} \;'
        r' \difl{x} \; \jacob{u,v}{x,y}',
    _display,
  ),
  (
    'diffcoeff variants',
    r'\diff.D.{f}{t} \; \diff.t.{y}{x} \; \diff.].{y}{x}[0] \;'
        r' \difs.s.{y}{x} \; \dl.+.{x,y} \; \difj.s.{u,v}{x,y} \;'
        r' \difsfrac{y}{x} \; \difdef{f}{W}{op-symbol=\mathrm{w}}'
        r' \diff.W.{f}{x}',
    _display,
  ),
  (
    'commath',
    r'\od{f}{x} \; \pd[2]{f}{x} \; \dod{y}{t} \; \tod{y}{t} \;'
        r' \dpd{u}{v} \; \tpd{u}{v} \; \dif x \; \Dif x \; \del{x} \;'
        r' \sbr{x} \; \cbr{y} \; \envert{x} \; \enVert{v} \; \intoo{a,b}'
        r' \; \intcc{a,b} \; \intco{a,b} \; \intoc{a,b}',
    _display,
  ),
  (
    'physics matrices',
    r'\mqty{\imat{2}} \; \mqty(\identitymatrix{2}) \;'
        r' \mqty(\xmat*{a}{2}{2}) \; \mqty(\xmatrix{0}{1}{2}) \;'
        r' \mqty(\zmat{2}{2}) \; \mqty(\zeromatrix{2}) \; \mqty(\pmat{x}) \;'
        r' \mqty(\paulimatrix{z}) \; \mqty(\paulixmatrix) \;'
        r' \mqty(\pauliymatrix) \; \mqty(\paulizmatrix) \;'
        r' \mqty(\dmat{1,2}) \; \mqty(\diagonalmatrix{a,b}) \;'
        r' \mqty(\admat{1,2}) \; \mqty(\antidiagonalmatrix{a,b})',
    _physics,
  ),
  (
    'more physics',
    r'\evaluated{x}_0^1 \; \acommutator{A}{B} \; \dyad{a}{b} \; \ev{A} \;'
        r' \vev{\phi} \; \matrixel{m}{A}{n} \; \fderivative{F}{g} \;'
        r' \pderivative{f}{x} \; \flatfrac{a}{b} \; \diffd x \; \vnabla \;'
        r' \varE \; \ordersymbol \; \divisionsymbol \; \imaginary \;'
        r' \principalvalue \; \braces{(}{)}{x} \;'
        r' \opbraces{\operatorname{f}}(x) \; \trigbraces{\operatorname{g}}(x)',
    _physics,
  ),
  (
    'nccmath',
    r'\medmath{\frac{a}{b}} \; \medop{\sum} \; \medint \; \mfrac{1}{2}'
        r' \; \mbinom{n}{k} \; \underrel{=}{\text{def}} \;'
        r' \eqalign{a&=b\cr c&=d} \useshortskip',
    _display,
  ),
  ('typical', r'\frac{a+b}{\sqrt{x^2+1}} = \sum_{i=1}^n x_i', _display),
];

void main() {
  final font = MathFont.latinModern;
  // Warm up (AOT caches, font tables, lazily built tables).
  for (var i = 0; i < 5; i++) {
    for (final (_, f, o) in _formulas) {
      layoutFormula(parseLatex(f, options: o), font: font);
    }
  }
  // The best of several batches: the least disturbed by the machine.
  const batches = 7, rounds = 200;
  for (final (name, f, o) in _formulas) {
    var parse = double.infinity, layout = double.infinity;
    for (var b = 0; b < batches; b++) {
      final p = Stopwatch(), l = Stopwatch();
      for (var r = 0; r < rounds; r++) {
        p.start();
        final result = parseLatex(f, options: o);
        p.stop();
        l.start();
        layoutFormula(result, font: font);
        l.stop();
      }
      parse = math.min(parse, p.elapsedMicroseconds / rounds);
      layout = math.min(layout, l.elapsedMicroseconds / rounds);
    }
    String us(double t) => t.toStringAsFixed(1).padLeft(8);
    print(
      '${name.padRight(20)} parse ${us(parse)} µs   layout ${us(layout)} µs',
    );
  }
}
