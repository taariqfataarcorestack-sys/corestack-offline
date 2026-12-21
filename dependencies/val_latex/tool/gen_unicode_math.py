#!/usr/bin/env python3
"""Regenerates lib/src/symbols/unicode_math.dart.

Usage:
  tool/gen_unicode_math.py <unicode-math-table.tex> <known names> <out.dart>

<unicode-math-table.tex> is from TeX Live (texmf-dist/tex/latex/
unicode-math). <known names> lists the commands val_latex defines without
the generated table, one per line (LatexCatalog.instance.allCommands with
the table emptied); those names are skipped, so the core tables keep their
meaning.
"""
import re
import sys
import unicodedata

table, known, out_path = sys.argv[1:4]
rows = re.findall(
    r'\\UnicodeMathSymbol\{"([0-9A-F]+)\}\{\\([A-Za-z]+)\s*\}'
    r'\{\\(math[a-z]+)\}\{([^}]*)\}',
    open(table).read())
ours = set(open(known).read().split('\n'))
new = [r for r in rows if '\\' + r[1] not in ours]


def plain_letter(c):
    return 0x41 <= c <= 0x5A or 0x61 <= c <= 0x7A or 0x370 <= c <= 0x3FF


classes = {
    'mathord': '_o', 'mathalpha': '_o', 'mathfence': '_o', 'mathrel': '_r',
    'mathbin': '_b', 'mathop': '_op', 'mathopen': '_open',
    'mathclose': '_close', 'mathpunct': '_p',
}
symbols, upright, accents = [], [], []
for cp, name, cls, _ in new:
    n = int(cp, 16)
    if 'accent' in cls:
        if cls != 'mathaccentoverlay':
            accents.append((name, n, 'wide' in cls, 'bot' in cls))
    elif cls == 'mathalpha' and plain_letter(n):
        upright.append((name, n))
    else:
        symbols.append((name, n, classes[cls]))


def quote(n):
    # NFC, as the parser normalizes input: \Angstrom is U+00C5, not U+212B.
    c = unicodedata.normalize('NFC', chr(n))
    return '\\' + c if c in "\\'$" else c


lines = [
    '// GENERATED from unicode-math-table.tex (the unicode-math package,',
    '// LPPL 1.3c) by val_latex/tool/gen_unicode_math.py: the package\'s symbol names',
    '// that val_latex has no other meaning for, with their code points and',
    '// classes. Do not edit by hand.',
    '',
    "part of 'symbols.dart';",
    '',
    r'/// unicode-math\'s symbol commands (`\lbag`, `\fint`, `\sslash`…).'
    .replace("\\'", "'"),
    'const Map<String, SymbolInfo> unicodeMathSymbols = {',
]
lines += [f"  r'\\{name}': SymbolInfo('{quote(n)}', {c})," for name, n, c in symbols]
lines += [
    '};',
    '',
    "/// unicode-math's upright letters (`\\mupalpha`), set as `\\mathrm` of",
    '/// the letter: the plain code point is italic in math.',
    'const Map<String, String> unicodeMathUpright = {',
]
lines += [f"  r'\\{name}': '{quote(n)}'," for name, n in upright]
lines += [
    '};',
    '',
    "/// unicode-math's accents: (combining character, wide, below).",
    'const Map<String, (String, bool, bool)> unicodeMathAccents = {',
]
lines += [
    f"  r'\\{name}': ('{chr(n)}', {str(w).lower()}, {str(b).lower()}),"
    for name, n, w, b in accents
]
lines.append('};')
open(out_path, 'w').write('\n'.join(lines) + '\n')
print(f'{len(rows)} names; {len(symbols)} symbols, {len(upright)} upright, '
      f'{len(accents)} accents written')
