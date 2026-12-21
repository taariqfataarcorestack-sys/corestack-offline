import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

void main() {
  test('pathTo walks from the root to a node', () {
    final r = parseLatex(r'x + \frac{1}{y}');
    final frac = r.root.nodes.last as FracNode;
    final y = (frac.denominator as RowNode).nodes.single;
    final path = r.pathTo(r.idOf(y));
    expect(path.first, same(r.root));
    expect(path, contains(frac));
    expect(path.last, same(y));
    expect(r.nodeById(r.idOf(frac)), same(frac));
    expect(r.pathTo('nope'), isEmpty);
  });
}
