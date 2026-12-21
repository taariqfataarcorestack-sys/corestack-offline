import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

List<int> at(String s) => [for (final b in lineBreaks(s)) b.offset];

void main() {
  test('classes come from the Unicode data', () {
    expect(lineBreakClass(0x41), 'AL');
    expect(lineBreakClass(0x20), 'SP');
    expect(lineBreakClass(0x4E2D), 'ID');
    expect(lineBreakClass(0x3002), 'CL');
    expect(lineBreakClass(0x28), 'OP');
    expect(lineBreakClass(0x31), 'NU');
  });

  test('spaces: break after the space', () {
    expect(at('hello big world'), [6, 10]);
    expect(at('a  b'), [3]);
  });

  test('ideographs break between characters, kinsoku holds', () {
    expect(at('中文字'), [1, 2]);
    // No break before 。 or after （.
    expect(at('中文。字'), [1, 3]);
    expect(at('中（文）'), [1]);
  });

  test('numbers, punctuation and hyphens', () {
    expect(at('3.14'), isEmpty);
    expect(at('-5'), isEmpty);
    expect(at(r'$10'), isEmpty);
    expect(at('10%'), isEmpty);
    expect(at('well-known'), [5]);
    expect(at('a, b'), [3]);
    expect(at('(a)'), isEmpty);
    expect(at('"a" b'), [4]);
  });

  test('combining marks and emoji stay with their base', () {
    expect(at('é x'), [3]);
    expect(at('👍🏽 x'), [5]);
    expect(at('🇧🇩🇯🇵'), [4]);
  });

  test('hard breaks', () {
    final b = lineBreaks('a\nb');
    expect(b.single.offset, 2);
    expect(b.single.mandatory, isTrue);
  });

  test('Hangul, Thai and Arabic', () {
    // Default UAX #14 allows breaks between Hangul syllables.
    expect(at('안녕 하세요'), [1, 3, 4, 5]);
    expect(at('مرحبا بالعالم'), [6]);
  });
}
