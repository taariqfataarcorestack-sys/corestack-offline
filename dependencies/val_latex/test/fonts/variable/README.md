# Variable font fixtures

`NotoSans-VF.ttf`: Noto Sans `[wdth,wght]` from google/fonts (SIL Open
Font License 1.1, `OFL-NotoSans.txt`), subset with HarfBuzz 14.5 keeping its
variations (`fvar`, `avar`, `gvar`, `HVAR`, `MVAR`, the `GDEF` variation
store):

    hb-subset 'NotoSans[wdth,wght].ttf' \
      --unicodes=41,56,54,61,65,66,69,6F,71,E9,25,20,301,308 -o NotoSans-VF.ttf

`NotoSans-VF-noHVAR.ttf`: the same with `HVAR` removed by fontTools
(`del font['HVAR']`), so advances come from the `gvar` phantom points.

`NotoSans-VF-avar2.ttf`: `NotoSans-VF.ttf` with its `avar` made version
2.0 by fontTools 4.66: the same segment maps, then an item variation store
over four regions (wght 0…1…1; wdth −1…−1…0; both; wght −1…−0.5…0) whose
rows move the weight by (0, −3000, 1200, 2500) and the width by (4000, 0,
−1500, −800) F2DOT14 units, reached through a delta-set index map that
swaps the rows. `NotoSans-VF-avar2-nomap.ttf` has the rows in axis order
and no map.

`NotoSans-VF-MATH.ttf`: `NotoSans-VF.ttf` with a `MATH` table built by
fontTools: constants, italics corrections (V, f), top accent attachments
(A, o), math kerning (V), an extended shape (T) and a vertical assembly
(T), some of whose MathValueRecords have VariationIndex device tables into
a new item variation data appended to `GDEF`'s store (regions wght −1,
wght +1, wdth −1, wght 0…0.61…1), and some hinting device tables
(MathLeading, A's accent) that must not vary.

`Recursive.ttf`: Recursive `[CASL,CRSV,MONO,slnt,wght]` from google/fonts
(SIL Open Font License 1.1, `OFL-Recursive.txt`), subset to `a` and `l`
(`hb-subset --text=al`); its `GSUB` feature variations swap them for
italic, sans and monospaced forms through `rvrn`.

`CFF2-Serif.otf`: Source Serif 4 Variable Roman (`wght`, `opsz`; release
4.005) from adobe-fonts/source-serif, SIL Open Font License 1.1
(`OFL-SourceSerif4.txt`). `CFF2` outlines with `blend`, three font DICTs
picked by FDSelect format 3:

    hb-subset SourceSerif4Variable-Roman.otf --text='AVTofiqé%gx&@Rk' \
      --layout-features='' -o CFF2-Serif.otf

`CFF2-Sans.otf`: Source Sans 3 VF Upright (`wght`; release 3.052) from
adobe-fonts/source-sans, SIL Open Font License 1.1
(`OFL-SourceSans3.txt`). Local subroutines and two item variation data
chosen by `vsindex`:

    hb-subset SourceSans3VF-Upright.otf --text='Aaxjq2ß(+=Œ&g' \
      --layout-features='' -o CFF2-Sans.otf

Both are Modified Versions under the OFL, so their `name` tables no longer
use the Reserved Font Name "Source" (renamed "VL CFF2 Serif" and "VL CFF2
Sans" by fontTools).

The expected numbers in `test/font_variations_test.dart` are HarfBuzz's
(`hb-shape --show-extents --variations=…`) and fontTools' (normalized
coordinates, `avar` 2.0 renormalization, `MATH` deltas from
`VarStoreInstancer`). Not shipped.
