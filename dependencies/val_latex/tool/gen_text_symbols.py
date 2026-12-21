#!/usr/bin/env python3
"""Regenerates lib/src/symbols/tu_text_symbols.dart.

Usage: tool/gen_text_symbols.py <tuenc.def> <known names> <out.dart>

<tuenc.def> is LaTeX's Unicode text encoding (texmf-dist/tex/latex/base):
every text symbol command with its code point. <known names> lists the
commands val_latex defines without the generated table; they are skipped.
"""
import re
import sys
import unicodedata

tuenc, known, out_path = sys.argv[1:4]
rows = re.findall(r'\\DeclareUnicodeSymbol\{\\([A-Za-z]+)\}\s*\{"([0-9A-Fa-f]+)\}',
                  open(tuenc).read())
ours = set(open(known).read().split('\n'))
new = [(n, int(c, 16)) for n, c in rows if '\\' + n not in ours]


def quote(n):
    # NFC, as the parser normalizes input: \textohm is U+03A9.
    c = unicodedata.normalize('NFC', chr(n))
    return '\\' + c if c in "\\'$" else c


lines = [
    "// GENERATED from tuenc.def (LaTeX's Unicode text encoding, LPPL 1.3c)",
    '// by val_latex/tool/gen_text_symbols.py: its text symbol commands that',
    '// val_latex has no other meaning for. Do not edit by hand.',
    '',
    "part of 'symbols.dart';",
    '',
    "/// LaTeX's text symbols (`\\textpm`, `\\guillemetleft`, `\\textnumero`…).",
    'const Map<String, String> tuTextSymbols = {',
]
lines += [f"  r'\\{n}': '{quote(c)}'," for n, c in new]
lines.append('};')
open(out_path, 'w').write('\n'.join(lines) + '\n')
print(f'{len(rows)} in tuenc.def; {len(new)} written')
