import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

// \cancel, \bcancel and \xcancel strokes overshoot the body as KaTeX's do
// (useval/val_latex#1): 0.2em above and below a single character, 0.2em
// left and right of anything wider, taking no space; 0.046em thick.
List<LineItem> strokes(MathLayout l) => l.items.whereType<LineItem>().toList();

void main() {
  const over = 0.2;

  test('a single character: the stroke overshoots above and below', () {
    final body = renderLatex('2');
    final l = renderLatex(r'\cancel{2}');
    final [s] = strokes(l);
    expect(s.x1, closeTo(0, 1e-9));
    expect(s.x2, closeTo(body.width, 1e-9));
    expect(s.y1, closeTo(body.depth + over, 1e-9)); // bottom left
    expect(s.y2, closeTo(-body.height - over, 1e-9)); // top right
    expect(s.thickness, closeTo(0.046, 1e-9));
    // The overshoot takes no space.
    expect(l.width, closeTo(body.width, 1e-9));
    expect(l.height, closeTo(body.height, 1e-9));
    expect(l.depth, closeTo(body.depth, 1e-9));
  });

  test('wider bodies: the stroke overshoots left and right', () {
    final body = renderLatex('x+1');
    final l = renderLatex(r'\cancel{x+1}');
    final [s] = strokes(l);
    expect(s.x1, closeTo(-over, 1e-9));
    expect(s.x2, closeTo(body.width + over, 1e-9));
    expect(s.y1, closeTo(body.depth, 1e-9));
    expect(s.y2, closeTo(-body.height, 1e-9));
    expect(l.width, closeTo(body.width, 1e-9));
  });

  test('\\bcancel and \\xcancel overshoot the same way', () {
    final y = renderLatex('y');
    final [b] = strokes(renderLatex(r'\bcancel{y}'));
    expect(b.y1, closeTo(-y.height - over, 1e-9)); // top left
    expect(b.y2, closeTo(y.depth + over, 1e-9)); // bottom right
    final x = strokes(renderLatex(r'\xcancel{z}'));
    expect(x, hasLength(2));
    final z = renderLatex('z');
    for (final s in x) {
      expect(
        [s.y1, s.y2].map((v) => v.abs()),
        containsAll([
          closeTo(z.height + over, 1e-9),
          closeTo(z.depth + over, 1e-9),
        ]),
      );
    }
  });

  test('one character through braces, colour and font is still one', () {
    for (final tex in [
      r'\cancel{{2}}',
      r'\cancel{\color{red}{2}}',
      r'\cancel{\mathbf{2}}',
    ]) {
      final l = renderLatex(tex);
      final [s] = strokes(l);
      expect(s.y1, closeTo(l.depth + over, 1e-9), reason: tex);
      expect(s.x1, closeTo(0, 1e-9), reason: tex);
    }
  });

  test('\\enclose{updiagonalstrike} is not \\cancel: corner to corner', () {
    final body = renderLatex('2');
    final [s] = strokes(renderLatex(r'\enclose{updiagonalstrike}{2}'));
    expect(s.x1, closeTo(0, 1e-9));
    expect(s.y1, closeTo(body.depth, 1e-9));
    expect(s.y2, closeTo(-body.height, 1e-9));
    expect(s.thickness, closeTo(0.04, 1e-9));
  });
}
