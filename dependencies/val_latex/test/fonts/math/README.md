# Math font fixtures

Subsets of OFL math fonts (`OFL.txt`) holding the glyphs the test corpus
used when they were made (2026-10-02) (and, through the MATH table, their size variants and assembly
parts), so `test/math_fonts_test.dart` lays the corpus out in designs
other than Latin Modern and STIX:

| File | Font | Source |
|---|---|---|
| `FiraMath.otf` | Fira Math 0.3.4 (sans-serif) | github.com/firamath/firamath |
| `LibertinusMath.otf` | Libertinus Math 7.051 | github.com/alerque/libertinus |
| `GaramondMath.otf` | Garamond-Math | github.com/YuanshengZhao/Garamond-Math |
| `NotoSansMath.ttf` | Noto Sans Math (TrueType outlines) | github.com/notofonts/math |

`FiraMath-Plain.otf` is Fira Math cut to `x` and `H`;
`FiraMath-FontMatrix.otf` the same with its CFF FontMatrix set to
`[0.0005 0 0.0001 0.0005 0 0]` by fontTools (a scaled, sheared font).

Made with `hb-subset --unicodes=<code points the corpus draws from the
font> --no-hinting`, the code points collected by laying the corpus out
with the full font. Not shipped.
