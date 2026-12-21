# Font fixtures

`NotoSans-Regular.ttf`: a plain TrueType (`glyf`) font with no `MATH`
table and no variations, for `test/font_file_test.dart` and
`test/font_variations_test.dart`. It is `variable/NotoSans-VF.ttf` (Noto
Sans, SIL Open Font License 1.1, `OFL-NotoSans.txt`) instanced at
`wght` 400, `wdth` 100 by fontTools 4.66:

    from fontTools.ttLib import TTFont
    from fontTools.varLib import instancer
    instancer.instantiateVariableFont(
        TTFont('variable/NotoSans-VF.ttf'), {'wght': 400, 'wdth': 100},
    ).save('NotoSans-Regular.ttf')

`math/` and `variable/` describe their own fixtures.
