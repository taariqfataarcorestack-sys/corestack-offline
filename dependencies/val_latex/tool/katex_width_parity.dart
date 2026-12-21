// Compares val_latex widths with KaTeX's as laid out by a browser.
//
// KaTeX leaves horizontal layout to the browser, so its widths can only be
// measured in one: this writes a page that renders the corpus with KaTeX
// (from ../tool/katex_parity/node_modules) and measures each formula, loads
// it in headless Chrome, and compares. Needs Node's `npm install` there and
// Chrome. Run with `just parity-widths` (`-v` lists every formula), or
// pass formulas to compare just those; `--structural` compares a set of
// layout structures instead of the corpus.
import 'dart:convert';
import 'dart:io';

import 'package:val_latex/val_latex.dart';

import '../test/corpus/corpus.dart';

const _chrome = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';

Future<void> main(List<String> args) async {
  final verbose = args.contains('-v');
  final chrome = Platform.environment['CHROME'] ?? _chrome;
  final dir = Directory('../tool/katex_parity').absolute;
  if (!File('${dir.path}/node_modules/katex/dist/katex.min.js').existsSync()) {
    stderr.writeln('Run `npm install` in ${dir.path} first.');
    exitCode = 1;
    return;
  }
  final given = args.where((a) => !a.startsWith('-')).toList();
  final formulas = given.isNotEmpty
      ? given
      : args.contains('--structural')
      ? _structural
      : corpus.where((f) => !_skip(f)).toList();
  for (final display in [false, true]) {
    final page = File('${dir.path}/widths.html')
      ..writeAsStringSync(_page(formulas, display));
    final result = await Process.run(chrome, [
      '--headless=new',
      '--disable-gpu',
      '--allow-file-access-from-files',
      '--virtual-time-budget=20000',
      '--dump-dom',
      page.uri.toString(),
    ]);
    page.deleteSync();
    final m = RegExp(
      r'<pre id="out">(.*?)</pre>',
      dotAll: true,
    ).firstMatch(result.stdout as String);
    if (m == null) {
      stderr.writeln('No measurements from Chrome:\n${result.stderr}');
      exitCode = 1;
      return;
    }
    final measured = (jsonDecode(_unescape(m[1]!)) as List).cast<Object?>();
    final rows = <(String, double, double)>[];
    var errors = 0;
    for (var i = 0; i < formulas.length; i++) {
      final w = measured[i];
      if (w == null) {
        errors++;
        continue;
      }
      final ours = renderLatex(
        formulas[i],
        parseOptions: const ParseOptions(trust: true),
        layoutOptions: LayoutOptions(
          displayMode: display,
          // KaTeX scales text-size glyphs in scripts; compare like with like
          // unless --tex-scripts asks for our default.
          scriptSizeGlyphs: args.contains('--tex-scripts'),
        ),
      );
      rows.add((formulas[i], (w as num).toDouble(), ours.width));
    }
    double diff((String, double, double) r) => (r.$2 - r.$3).abs();
    rows.sort((a, b) => diff(b).compareTo(diff(a)));
    int within(double t) => rows.where((r) => diff(r) <= t).length;
    String pct(int n) =>
        rows.isEmpty ? '-' : '${(100 * n / rows.length).round()}%';
    stdout.writeln(
      '${display ? 'DISPLAY' : 'INLINE'} widths: ${rows.length} compared, '
      '$errors KaTeX errors; within 0.05em: ${pct(within(0.05))}, '
      '0.1em: ${pct(within(0.1))}, 0.25em: ${pct(within(0.25))}, '
      '0.5em: ${pct(within(0.5))}',
    );
    for (final r in rows.take(verbose ? rows.length : 15)) {
      stdout.writeln(
        '  ${diff(r).toStringAsFixed(3)}  katex ${r.$2.toStringAsFixed(3)}  '
        'ours ${r.$3.toStringAsFixed(3)}  ${r.$1}',
      );
    }
  }
}

String _unescape(String s) => s
    .replaceAll('&quot;', '"')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&amp;', '&');

/// Layout structures with few distinct glyphs, so that differences come
/// from layout rather than from the two fonts' glyph widths.
const _structural = [
  r'\frac12', r'\frac{a}{b}', r'\tfrac{a}{b}', r'\dfrac{a}{b}', //
  r'{a \over b}', r'\binom{n}{k}', r'\cfrac{1}{1+\cfrac{1}{x}}',
  r'\sqrt2', r'\sqrt{x}', r'\sqrt[3]{x}', r'\sqrt{\frac{a}{b}}',
  'x^2', 'x_i', 'x^2_i', 'e^{-x^2}', "a'", "a''", r'x^{y^z}',
  r'\sum_{i=1}^n', r'\int_0^1', r'\lim_{x\to0}', r'\prod_k',
  r'\left(x\right)', r'\left(\frac{a}{b}\right)', r'\left[x\right]',
  r'\big(', r'\Big(', r'\bigg(', r'\Bigg(',
  'a+b', 'a=b', 'a+b=c', '-a', 'a,b', r'a\cdot b', r'a \le b',
  r'\sin x', r'\log_2 x', r'\operatorname{f}(x)',
  r'\hat{a}', r'\bar{y}', r'\vec{v}', r'\acute{a}', r'\widehat{ac}',
  r'\overline{AB}', r'\underline{AB}', r'\overrightarrow{AB}',
  r'\overbrace{a+b+c}', r'\underbrace{x+y}_{k}', r'\stackrel{!}{=}',
  r'\text{a}', r'\text{if } x', r'\mathrm{d}x', r'\mathbf{v}',
  r'\begin{matrix}a&b\\c&d\end{matrix}',
  r'\begin{pmatrix}1&2\\3&4\end{pmatrix}',
  r'\begin{cases}a&b\\c&d\end{cases}',
  r'\begin{aligned}a&=b\\c&=d\end{aligned}',
  r'x \quad y', r'a\,b', r'a\;b', r'a\!b', r'\cdots', r'\ldots',
  r'\set{x|x<5}', r'x \pmod a', r'a \bmod b', r'\boxed{x}',
  r'\cancel{x}', r'\xrightarrow{abc}', r'\overset{!}{=}',
];

/// Formulas KaTeX lays out differently by design (see katex_parity.dart).
bool _skip(String f) => f.contains(r'\\') || f.contains(r'\newline');

String _page(List<String> formulas, bool display) =>
    '''
<!doctype html>
<meta charset="utf-8">
<link rel="stylesheet" href="node_modules/katex/dist/katex.min.css">
<script src="node_modules/katex/dist/katex.min.js"></script>
<body style="font-size:100px">
<div id="host"></div>
<pre id="out"></pre>
<script>
const formulas = ${jsonEncode(formulas)};
document.fonts.ready.then(async () => {
  const host = document.getElementById('host');
  const out = [];
  // Load every KaTeX font before measuring.
  host.innerHTML = katex.renderToString(
    '\\\\mathbb{R}\\\\mathcal{A}\\\\mathfrak{A}\\\\mathscr{A}\\\\mathsf{A}\\\\mathtt{A}' +
    '\\\\sum\\\\int\\\\left(\\\\frac{a}{b}\\\\right)\\\\Bigg(\\\\bigg(\\\\Big(\\\\big(\\\\text{\\\\textbf{a}\\\\textit{a}}',
    {displayMode: true});
  await document.fonts.ready;
  await new Promise((r) => setTimeout(r, 500));
  for (const f of formulas) {
    try {
      const span = document.createElement('span');
      katex.render(f, span, {
        displayMode: $display, throwOnError: true, trust: true, strict: 'ignore',
      });
      host.replaceChildren(span);
      const html = span.querySelector('.katex-html');
      // Display mode centres a full-width block; measure its content.
      let width = 0;
      for (const base of html.querySelectorAll(':scope > .base')) {
        width += base.getBoundingClientRect().width;
      }
      // .katex sets font-size: 1.21em; widths in KaTeX's own em.
      out.push(width / parseFloat(getComputedStyle(span.querySelector('.katex')).fontSize));
    } catch (e) {
      out.push(null);
    }
  }
  document.getElementById('out').textContent = JSON.stringify(out);
});
</script>
''';
