import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

/// Every command of the catalog, in argument shapes it may meet.
final _shapes = <String Function(String)>[
  (x) => x,
  (x) => '$x{a}',
  (x) => '$x{a}{b}',
  (x) => '$x[2]{a}{b}',
  (x) => 'p $x q',
  (x) => '$x{a}{b}{c}',
  (x) => 'x^{$x}',
  (x) => '\\frac{$x}{2}',
  (x) => '\\text{$x}',
  (x) => '$x*{a}{b}',
  (x) => '$x(a)',
];

/// Inputs whose toLatex lays out differently, for a reason: math
/// commands inside `\text`, and `\prescript` reading `[` and `(` as its
/// arguments.
bool _known(String tex) =>
    tex.startsWith(r'\text{') || tex.startsWith(r'\prescript');

void main() {
  final cases = [
    for (final cmd in LatexCatalog.instance.allCommands)
      for (final shape in _shapes) shape(cmd),
  ];

  test('no command crashes parsing, layout, toLatex or speech', () {
    final crashes = <String>[];
    for (final tex in cases) {
      try {
        final r = parseLatex(tex);
        renderLatex(tex);
        renderLatex(
          tex,
          layoutOptions: const LayoutOptions(displayMode: true, maxWidth: 3),
        );
        toLatex(r);
        toSpeech(r);
      } catch (e) {
        crashes.add('$tex: $e');
      }
    }
    expect(crashes, isEmpty);
  });

  test('toLatex gives back a formula that lays out the same', () {
    final different = <String>[];
    for (final tex in cases) {
      final r = parseLatex(tex);
      if (r.hasErrors || r.incomplete || _known(tex)) continue;
      final back = toLatex(r);
      final again = parseLatex(back);
      final a = renderLatex(tex);
      final b = renderLatex(back);
      if (again.hasErrors ||
          (a.width - b.width).abs() > 1e-4 ||
          ((a.height + a.depth) - (b.height + b.depth)).abs() > 1e-4) {
        different.add('$tex => $back');
      }
    }
    expect(different, isEmpty);
  });
}
