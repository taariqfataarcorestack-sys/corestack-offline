import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

MathLayout rtl(String s, {DigitStyle digits = DigitStyle.western}) =>
    renderLatex(
      s,
      layoutOptions: LayoutOptions(
        mathDirection: MathDirection.rtl,
        digits: digits,
      ),
    );

MathLayout ltr(String s) => renderLatex(s);

void main() {
  test('the formula keeps its size when mirrored', () {
    final a = ltr(r'\frac{a}{b} + \sqrt{x}');
    final b = rtl(r'\frac{a}{b} + \sqrt{x}');
    expect(b.width, closeTo(a.width, 1e-9));
    expect(b.height, closeTo(a.height, 1e-9));
    expect(b.rtl, isTrue);
  });

  test('order is reversed: the first term is on the right', () {
    final g = rtl('a+b').items.whereType<GlyphItem>().toList();
    expect(g.first.x, greaterThan(g.last.x));
  });

  test('superscripts go to the left of the base', () {
    final g = rtl('x^2').items.whereType<GlyphItem>().toList();
    expect(g[1].x, lessThan(g[0].x));
  });

  test(
    'radicals, operators and brackets are drawn mirrored; letters are not',
    () {
      final items = rtl(r'\sqrt{x} \sum (a) \to').items.whereType<GlyphItem>();
      final font = MathFont.latinModern;
      GlyphItem find(int cp) =>
          items.firstWhere((g) => g.glyph == font.glyph(cp));
      expect(find(0x221A).flipped, isTrue);
      expect(find(0x2211).flipped, isTrue);
      expect(find(0x28).flipped, isTrue);
      expect(find(0x2192).flipped, isTrue);
      expect(find(0x1D44E).flipped, isFalse); // italic a
    },
  );

  test('numbers keep their digit order', () {
    final g = rtl('123').items.whereType<GlyphItem>().toList();
    expect(g[0].x, lessThan(g[1].x));
    expect(g[1].x, lessThan(g[2].x));
  });

  test('Arabic-Indic digits and separators', () {
    final t = rtl(
      // A thousands comma in braces, as in TeX (a bare one is a list).
      '3.14 + 1{,}000',
      digits: DigitStyle.arabicIndic,
    ).items.whereType<TextItem>().map((t) => t.text).toList();
    expect(t, containsAll(['٣٫١٤', '١٬٠٠٠']));
  });

  test('Persian digits, also in superscripts', () {
    final t = renderLatex(
      'x^2 + 45',
      layoutOptions: const LayoutOptions(digits: DigitStyle.persian),
    ).items.whereType<TextItem>().map((t) => t.text).toList();
    expect(t, ['۲', '۴۵']);
  });

  test('localised operator names', () {
    final t = renderLatex(
      r'\sin x + \lim_{n} a',
      layoutOptions: const LayoutOptions(operatorNames: arabicOperatorNames),
    ).items.whereType<TextItem>().map((t) => t.text).toList();
    expect(t, ['جا', 'نها']);
  });

  test('automatic equation numbers use the digit style', () {
    final l = renderLatex(
      r'\begin{align} a \end{align}',
      layoutOptions: const LayoutOptions(
        displayMode: true,
        digits: DigitStyle.arabicIndic,
      ),
    );
    final number = l.equationNumbers.single.box.items
        .whereType<TextItem>()
        .single;
    expect(number.text, '(١)');
  });

  test('Arabic operator names stretch with kashida over wide limits', () {
    const o = LayoutOptions(
      mathDirection: MathDirection.rtl,
      operatorNames: arabicOperatorNames,
      displayMode: true,
    );
    String name(String f, LayoutOptions options) => renderLatex(
      f,
      layoutOptions: options,
    ).items.whereType<TextItem>().first.text;
    final wide = name(r'\lim_{x + y + z \to 1000000}', o);
    expect(wide, contains('\u0640'));
    expect(name(r'\lim_{x}', o), isNot(contains('\u0640')));
    expect(
      name(r'\lim_{x + y + z \to 1000000}', o.copyWith(kashida: false)),
      isNot(contains('\u0640')),
    );
  });
}
