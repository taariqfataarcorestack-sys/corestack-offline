import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

/// Every path item in [items], inside text runs and composites too.
Iterable<PathItem> _paths(List<DisplayItem> items) sync* {
  for (final i in items) {
    switch (i) {
      case PathItem():
        yield i;
      case TextItem(:final glyphs?):
        yield* _paths(glyphs);
      case CompositeItem():
        yield* _paths(i.backdrop);
        yield* _paths(i.source);
      default:
    }
  }
}

void _expectSameShape(PathItem p) {
  final g = p.source!;
  final drawn = g.transform.path(g.font.outline(g.glyph).commands);
  expect(drawn.length, p.commands.length);
  for (var i = 0; i < drawn.length; i++) {
    final (a, b) = (drawn[i], p.commands[i]);
    expect(a.runtimeType, b.runtimeType);
    if (a case MoveTo(:final x, :final y) || LineTo(:final x, :final y)) {
      final (bx, by) = switch (b) {
        MoveTo(:final x, :final y) || LineTo(:final x, :final y) => (x, y),
        _ => (double.nan, double.nan),
      };
      expect(x, closeTo(bx, 1e-9));
      expect(y, closeTo(by, 1e-9));
    }
  }
}

void main() {
  // \Finv and \Game turn a letter, \circledS circles one; \bigcurlyvee is
  // an ordinary-size glyph scaled up to a large operator.
  for (final tex in [r'\Finv', r'\Game', r'\circledS', r'\bigcurlyvee']) {
    test('$tex keeps the glyph it was drawn from', () {
      final layout = layoutFormula(parseLatex(tex));
      final sourced = _paths(layout.items).where((p) => p.source != null);
      expect(sourced, isNotEmpty);
      sourced.forEach(_expectSameShape);
    });
  }

  test('a moved or mirrored path keeps its glyph in step', () {
    final rtl = layoutFormula(
      parseLatex(r'a\Finv'),
      options: const LayoutOptions(mathDirection: MathDirection.rtl),
    );
    final sourced = _paths(rtl.items).where((p) => p.source != null);
    expect(sourced, isNotEmpty);
    sourced.forEach(_expectSameShape);
  });

  test('the glyph survives layout in the background', () async {
    final layout = await layoutInBackground(r'x+\Game');
    final sourced = _paths(layout.items).where((p) => p.source != null);
    expect(sourced, isNotEmpty);
    sourced.forEach(_expectSameShape);
  });
}
