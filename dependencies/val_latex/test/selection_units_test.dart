import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

void main() {
  test('deep selection units: every atom, widened to whole structures', () {
    const src = r'x+\frac{ab}{cd}+y^{23}';
    final r = parseLatex(src);
    final units = deepSelectionUnits(r, layoutFormula(r));
    String text(SourceSpan s) => src.substring(s.start, s.end);
    expect(
      [for (final u in units) text(u.span)],
      ['x', '+', 'a', 'b', 'c', 'd', '+', 'y', '2', '3'],
    );
    // Inside one row: just those atoms.
    expect(text(selectedSpan(units, 2, 4)), 'ab');
    expect(text(selectedSpan(units, 8, 9)), '2');
    // Numerator to denominator: the fraction.
    expect(text(selectedSpan(units, 3, 5)), r'\frac{ab}{cd}');
    // Outside to inside: the whole structure the inside end is in.
    expect(text(selectedSpan(units, 0, 3)), r'x+\frac{ab}{cd}');
    expect(text(selectedSpan(units, 6, 9)), '+y^{23}');
  });
}
