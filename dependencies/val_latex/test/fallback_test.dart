// Reads a test font from disk.
@TestOn('vm')
library;

import 'dart:io';

import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

void main() {
  test('symbols the math font lacks come from fallback fonts', () {
    final hebrew = MathFont.symbols(
      File(
        '../val_latex_flutter/test/fonts/NotoSansHebrew.ttf',
      ).readAsBytesSync(),
    );
    expect(MathFont.latinModern.has(0x20AA), isFalse);
    final l = renderLatex('₪ 5', fallbackFonts: [hebrew]);
    final glyph = l.items.whereType<GlyphItem>().first;
    expect(identical(glyph.font, hebrew), isTrue);
    expect(l.items.whereType<TextItem>(), isEmpty);
  });

  test('symbols Latin Modern Math lacks come from STIX Two Math', () {
    final star = renderLatex('★');
    expect(star.items.whereType<TextItem>(), isEmpty);
    expect(
      star.items.whereType<GlyphItem>().single.font,
      same(MathFont.stixTwo),
    );
  });

  test('a symbol no bundled font has can be a visible box', () {
    // A math-block character neither font draws (the astrological signs
    // of U+2BD0–2BFF; the block's arrows are drawn).
    final missing = String.fromCharCode(
      [for (var cp = 0x2BD0; cp < 0x2C00; cp++) cp].firstWhere(
        (cp) =>
            MathFont.latinModern.glyph(cp) == 0 &&
            MathFont.stixTwo.glyph(cp) == 0,
      ),
    );
    final shaped = renderLatex(missing);
    expect(shaped.items.whereType<TextItem>(), hasLength(1));
    final boxed = renderLatex(
      missing,
      layoutOptions: const LayoutOptions(missingGlyphs: MissingGlyphs.box),
    );
    final path = boxed.items.whereType<PathItem>().single;
    expect(path.fill, isFalse);
    // Letters of other scripts are never boxed.
    final arabic = renderLatex(
      'س',
      layoutOptions: const LayoutOptions(missingGlyphs: MissingGlyphs.box),
    );
    expect(arabic.items.whereType<PathItem>(), isEmpty);
  });
}
