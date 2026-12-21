import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:val_latex/advanced.dart';

void main() {
  final lm = MathFont.latinModern;
  final f = lm.font;

  group('Latin Modern Math tables', () {
    test('basic tables', () {
      expect(f.unitsPerEm, 1000);
      expect(f.familyName, 'Latin Modern Math');
      expect(f.glyphCount, greaterThan(4000));
      expect(f.tableTags, containsAll(['CFF ', 'MATH', 'cmap', 'hmtx']));
      expect(f.xHeight, closeTo(431, 5));
    });

    test('cmap maps ASCII, Greek and math alphanumerics', () {
      for (final c in ['x', 'A', '(', '=', 'α', '∑', '∫', '√']) {
        expect(lm.has(c.runes.single), isTrue, reason: c);
      }
      expect(lm.has(0x1D465), isTrue); // 𝑥 math italic x
      expect(lm.has(0x1D53D), isTrue); // 𝔽 double-struck F
      expect(lm.glyph(0x10FFFF), 0);
    });

    test('MATH constants look like Computer Modern', () {
      expect(lm.constant('axisHeight'), closeTo(0.25, 0.001));
      expect(lm.constant('fractionRuleThickness'), closeTo(0.04, 0.001));
      expect(lm.constant('scriptPercentScaleDown'), closeTo(0.7, 0.001));
      expect(lm.constant('scriptScriptPercentScaleDown'), closeTo(0.5, 0.001));
      expect(lm.constants, hasLength(MathConstants.names.length));
    });

    test('glyph metrics come from the outline', () {
      final x = lm.metrics(lm.glyph('x'.codeUnitAt(0)));
      expect(x.height, closeTo(lm.xHeight, 0.02));
      expect(x.depth, closeTo(0, 0.02));
      expect(x.advance, greaterThan(0.4));
      final g = lm.metrics(lm.glyph('g'.codeUnitAt(0)));
      expect(g.depth, greaterThan(0.15));
      final paren = lm.metrics(lm.glyph('('.codeUnitAt(0)));
      expect(paren.height + paren.depth, closeTo(1.0, 0.05));
    });

    test('italic correction and accent attachment', () {
      final f = lm.metrics(lm.glyph(0x1D453)); // 𝑓
      expect(f.italicCorrection, greaterThan(0));
      final a = lm.metrics(lm.glyph(0x1D44E)); // 𝑎
      expect(a.topAccentAttachment, greaterThan(a.left));
      expect(a.topAccentAttachment, lessThan(a.right));
    });

    test('vertical stretch: variants then an assembly', () {
      final paren = lm.verticalStretch(lm.glyph('('.codeUnitAt(0)))!;
      expect(paren.variants.length, greaterThan(3));
      final heights = paren.variants.map((v) => v.$2).toList();
      expect(heights, orderedEquals([...heights]..sort()));
      expect(paren.parts, isNotEmpty);
      expect(paren.parts.any((p) => p.isExtender), isTrue);
      final sum = lm.verticalStretch(lm.glyph('∑'.runes.single))!;
      expect(sum.variants.length, greaterThanOrEqualTo(2));
    });

    test('horizontal stretch for wide accents and arrows', () {
      final hat =
          lm.horizontalStretch(lm.glyph(0x0302)) ??
          lm.horizontalStretch(lm.glyph('^'.codeUnitAt(0)));
      expect(hat, isNotNull);
      final arrow = lm.horizontalStretch(lm.glyph('→'.runes.single))!;
      expect(arrow.parts, isNotEmpty);
      expect(lm.minConnectorOverlap, greaterThan(0));
    });

    test('a font without math kerning returns none', () {
      expect(lm.kern(lm.glyph(0x1D434)), isNull);
      expect(lm.kernAt(lm.glyph(0x1D434), MathKernCorner.topRight, 0.5), 0);
    });

    test('every glyph outline parses', () {
      for (var g = 0; g < f.glyphCount; g++) {
        final p = lm.outline(g);
        final b = p.bounds;
        expect(b.xMin <= b.xMax, isTrue, reason: 'glyph $g');
      }
    });

    test('outline of x is closed contours', () {
      final p = lm.outline(lm.glyph('x'.codeUnitAt(0)));
      expect(p.commands.first, isA<MoveTo>());
      expect(p.commands.last, isA<ClosePath>());
      expect(p.toSvgPathData(), startsWith('M'));
    });
  });

  group('errors', () {
    test('not a font', () {
      expect(
        () => OpenTypeFont.parse(Uint8List.fromList([0, 1, 2, 3, 4, 5, 6, 7])),
        throwsA(isA<FontFormatException>()),
      );
    });
  });
}
