import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

List<String> painted(MathLayout l) => [
  for (final i in l.items)
    switch (i) {
      GlyphItem() =>
        'g${i.glyph}@${i.x.toStringAsFixed(4)},'
            '${i.y.toStringAsFixed(4)}',
      RectItem() => 'r${i.x.toStringAsFixed(4)}',
      _ => i.runtimeType.toString(),
    },
];

void main() {
  tearDownAll(stopBackgroundLayout);

  test('encode / decode keeps a layout identical', () {
    for (final f in [
      r'\frac{a}{b} + \sqrt{x}',
      r'\left(\sum_{i=1}^n x_i\right)^2 \tag{1}',
      r'\text{hello} \boxed{y} \cancel{z}',
    ]) {
      final l = renderLatex(
        f,
        layoutOptions: const LayoutOptions(displayMode: true),
      );
      final back = decodeLayout(encodeLayout(l), [MathFont.latinModern]);
      expect(painted(back), painted(l));
      expect(back.width, l.width);
      expect(back.equationNumbers.length, l.equationNumbers.length);
      expect(
        identical(
          (back.items.whereType<GlyphItem>().first).font,
          MathFont.latinModern,
        ),
        isTrue,
      );
    }
  });

  test('composites, sweeps and slanted text survive the transfer', () {
    const l = MathLayout(
      Box(3, 1, 0, [
        CompositeItem(
          [RectItem(0, -1, 2, 1)],
          [
            FillItem([
              MoveTo(0, 0),
              LineTo(1, 0),
              LineTo(1, -1),
              ClosePath(),
            ], SweepFill(0, 0, 0, 3, [(0, null), (1, LatexColor(0xFF00FF00))])),
          ],
          CompositeMode.multiply,
        ),
        TextItem('a', TextFont(slanted: true), 0, 0, 1, 0.5),
      ]),
    );
    final back = decodeLayout(encodeLayout(l), [MathFont.latinModern]);
    final c = back.items.whereType<CompositeItem>().single;
    expect(c.mode, CompositeMode.multiply);
    expect(c.source.single, isA<FillItem>());
    expect((c.source.single as FillItem).fill, isA<SweepFill>());
    expect(back.items.whereType<TextItem>().single.font.slanted, isTrue);
  });

  test('reflected text and images survive the transfer', () {
    const l = MathLayout(
      Box(2, 1, 0, [
        TextItem('a', TextFont(), 0, 0, 1, 0.5, reflected: true),
        ImageItem('x.png', 1, -1, 1, 1, reflected: true),
      ]),
    );
    final back = decodeLayout(encodeLayout(l), [MathFont.latinModern]);
    expect(back.items.whereType<TextItem>().single.reflected, isTrue);
    expect(back.items.whereType<ImageItem>().single.reflected, isTrue);
  });

  test('background layout matches foreground layout', () async {
    const f = r'x = \frac{-b \pm \sqrt{b^2-4ac}}{2a}';
    final bg = await layoutInBackground(f);
    expect(painted(bg), painted(renderLatex(f)));
    // Several at once.
    final all = await Future.wait([
      for (final g in [r'a', r'\sum_k k', r'\int_0^1 x\,dx'])
        layoutInBackground(g),
    ]);
    expect(all, hasLength(3));
  });

  test('line spans survive the transfer', () {
    final l = renderLatex(
      List.filled(30, r'a + b').join(' + '),
      layoutOptions: const LayoutOptions(maxWidth: 6),
    );
    expect(l.lineSpans, isNotEmpty);
    final back = decodeLayout(encodeLayout(l), [MathFont.latinModern]);
    expect(back.lineSpans, l.lineSpans);
  });

  test('a parse error keeps its type across the isolate', () async {
    await expectLater(
      layoutInBackground(
        r'\zzz',
        parseOptions: const ParseOptions(throwOnError: true),
      ),
      throwsA(isA<LatexParseException>()),
    );
  });

  test('stopping while the worker starts fails the request', () async {
    stopBackgroundLayout();
    final pending = layoutInBackground(r'\frac{a}{b}');
    stopBackgroundLayout();
    await expectLater(pending, throwsA(isA<StateError>()));
    // A later request starts a new worker.
    expect((await layoutInBackground('x')).items, isNotEmpty);
  }, testOn: 'vm');
}
