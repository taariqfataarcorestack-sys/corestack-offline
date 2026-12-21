// Compares val_latex box heights and depths with KaTeX's on the corpus.
//
// Needs Node and `npm install` in ../tool/katex_parity. Run with
// `just parity`. Prints the worst differences and a summary; pass
// formulas to compare just those.
import 'dart:convert';
import 'dart:io';

import 'package:val_latex/val_latex.dart';

import '../test/corpus/corpus.dart';

Future<void> main(List<String> args) async {
  final verbose = args.contains('-v');
  for (final display in [false, true]) {
    final proc = await Process.start('node', [
      '../tool/katex_parity/measure.js',
      if (display) '--display',
    ]);
    final given = args.where((a) => !a.startsWith('-')).toList();
    final formulas = given.isNotEmpty
        ? given
        : corpus.where((f) => !_skip(f)).toList();
    for (final f in formulas) {
      proc.stdin.writeln(jsonEncode(f));
    }
    await proc.stdin.close();
    final lines = await proc.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .toList();
    final rows = <(String, double, double, double, double)>[];
    var errors = 0;
    for (final line in lines) {
      final m = jsonDecode(line) as Map<String, Object?>;
      final f = m['formula']! as String;
      if (m['error'] != null) {
        errors++;
        if (verbose) stdout.writeln('KaTeX error: $f: ${m['error']}');
        continue;
      }
      final l = renderLatex(
        f,
        parseOptions: const ParseOptions(trust: true),
        layoutOptions: LayoutOptions(
          displayMode: display,
          // Like KaTeX: text-size glyphs scaled in scripts.
          scriptSizeGlyphs: args.contains('--tex-scripts'),
        ),
      );
      rows.add((
        f,
        (m['height']! as num).toDouble(),
        (m['depth']! as num).toDouble(),
        l.height,
        l.depth,
      ));
    }
    double diff((String, double, double, double, double) r) =>
        (r.$2 - r.$4).abs() > (r.$3 - r.$5).abs()
        ? (r.$2 - r.$4).abs()
        : (r.$3 - r.$5).abs();
    rows.sort((a, b) => diff(b).compareTo(diff(a)));
    int within(double t) => rows.where((r) => diff(r) <= t).length;
    stdout.writeln(
      '${display ? 'DISPLAY' : 'INLINE'}: ${rows.length} compared, '
      '$errors KaTeX errors; within 0.05em: ${within(0.05)}, '
      '0.1em: ${within(0.1)}, 0.2em: ${within(0.2)}',
    );
    for (final r in rows.take(verbose ? rows.length : 12)) {
      stdout.writeln(
        '  ${diff(r).toStringAsFixed(3)}  katex h${r.$2.toStringAsFixed(3)} '
        'd${r.$3.toStringAsFixed(3)}  ours h${r.$4.toStringAsFixed(3)} '
        'd${r.$5.toStringAsFixed(3)}  ${r.$1}',
      );
    }
  }
}

/// Formulas KaTeX lays out differently by design (line breaks flow as
/// text, not stacked lines; our extensions it lacks).
bool _skip(String f) => f.contains(r'\\ c') || f.contains(r'\newline');
