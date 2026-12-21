// TeX and LaTeX kernel commands: definitions, registers, conditionals,
// plain TeX's constructs, and the leniencies for input that is otherwise an
// error.

import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

String dump(String input) => parseLatex(input).dump();

/// [a] parses to the same tree as [b].
void same(String a, String b) => expect(dump(a), dump(b), reason: a);

List<String> codes(String input) =>
    parseLatex(input).diagnostics.map((d) => d.code).toList();

List<String> errors(String input) =>
    parseLatex(input).errors.map((d) => d.code).toList();

String tex(String input) => toLatex(parseLatex(input));

MathLayout lay(String input, {bool display = false}) => layoutFormula(
  parseLatex(input, options: ParseOptions(displayMode: display)),
  options: LayoutOptions(displayMode: display),
);

ArrayNode firstArray(MathNode n) {
  if (n is ArrayNode) return n;
  for (final c in n.children) {
    try {
      return firstArray(c);
    } on StateError {
      continue;
    }
  }
  throw StateError('no array');
}

void main() {
  group('B1 \\\\*', () {
    test('the star is not content', () {
      same(
        r'\begin{aligned}a\\*b\end{aligned}',
        r'\begin{aligned}a\\b\end{aligned}',
      );
      same(
        r'\begin{aligned}a\\*[4pt]b\end{aligned}',
        r'\begin{aligned}a\\[4pt]b\end{aligned}',
      );
      same(r'a\\*b', r'a\\b');
    });
  });

  group('B2 B3 vertical position', () {
    test('[t] [b] [c] are options, not content', () {
      for (final env in ['aligned', 'gathered']) {
        final r = parseLatex('\\begin{$env}[t]a\\\\b\\end{$env}');
        expect(r.errors, isEmpty);
        expect(firstArray(r.root).position, 't');
        expect(r.dump(), isNot(contains('"["')));
      }
      expect(
        firstArray(
          parseLatex(r'\begin{array}[b]{cc}a&b\end{array}').root,
        ).position,
        'b',
      );
      final at = parseLatex(r'\begin{alignedat}[t]{2}a&b\end{alignedat}');
      expect(at.errors, isEmpty);
      expect(firstArray(at.root).position, 't');
      expect(
        firstArray(
          parseLatex(r'\begin{aligned}[c]a\end{aligned}').root,
        ).position,
        isNull,
      );
    });

    test('other brackets stay content', () {
      expect(dump(r'\begin{aligned}[a,b]&=c\end{aligned}'), contains('"["'));
    });

    test('[t] puts the first row on the baseline', () {
      final c = lay(r'\begin{aligned}a\\b\\c\end{aligned}');
      final t = lay(r'\begin{aligned}[t]a\\b\\c\end{aligned}');
      final b = lay(r'\begin{aligned}[b]a\\b\\c\end{aligned}');
      expect(t.height, lessThan(c.height));
      expect(b.depth, lessThan(c.depth));
      expect(tex(r'\begin{aligned}[t]a\end{aligned}'), contains('[t]'));
    });
  });

  group(r'B4 \[ \] and $ inside a formula', () {
    test(r'\[…\] is display-style math, with a warning', () {
      final r = parseLatex(r'\[x\]');
      expect(r.errors, isEmpty);
      expect(codes(r'\[x\]'), ['displayMathInMath']);
      expect(r.dump(), contains('style="display"'));
      expect(errors(r'a\]'), ['unmatchedBracket']);
    });

    test(r'$…$ is a wrapper, $$…$$ display style', () {
      same(r'a $b$ c', r'a\(b\)c');
      expect(codes(r'a$b$c'), ['mathShiftInMath']);
      expect(dump(r'$$x$$'), contains('style="display"'));
      expect(errors(r'a $ b'), ['misplacedDollar']);
    });
  });

  group('B5 B8 B10 kernel commands', () {
    test(r'\ensuremath', () {
      same(r'\ensuremath{x}', 'x');
      same(r'\text{\ensuremath{x}}', r'\text{$x$}');
    });

    test(r'\DeclareRobustCommand defines or redefines', () {
      same(r'\DeclareRobustCommand{\abs}[1]{|#1|}\abs{x}', '|x|');
      same(r'\DeclareRobustCommand*\alpha{A}\alpha', 'A');
      expect(codes(r'\DeclareRobustCommand\alpha{A}\alpha'), isEmpty);
    });

    test(r'\protect, \makeatletter, \makeatother', () {
      same(r'\protect\alpha', r'\alpha');
      same(r'\makeatletter\def\a@b{x}\a@b\makeatother', 'x');
    });
  });

  group('B6 environments', () {
    test(r'\newenvironment with arguments and a default', () {
      same(
        r'\newenvironment{two}[2][d]{(#1,#2:}{)}\begin{two}{x}y\end{two}',
        r'\begingroup(d,x:y)\endgroup',
      );
      same(
        r'\newenvironment{two}[2][d]{(#1,#2:}{)}\begin{two}[o]{x}y\end{two}',
        r'\begingroup(o,x:y)\endgroup',
      );
    });

    test('an environment around another', () {
      same(
        r'\newenvironment{mym}{\left(\begin{matrix}}{\end{matrix}\right)}'
            r'\begin{mym}a&b\\c&d\end{mym}',
        r'\begingroup\left(\begin{matrix}a&b\\c&d\end{matrix}\right)'
            r'\endgroup',
      );
    });

    test(r'\renewenvironment of a built-in one', () {
      final r = parseLatex(
        r'\renewenvironment{equation}{[}{]}\begin{equation}x\end{equation}',
      );
      expect(r.diagnostics, isEmpty);
      expect(r.dump(), dump(r'\begingroup[x]\endgroup'));
    });

    test('definitions are local to their group', () {
      expect(
        errors(r'{\newenvironment{e}{}{}}\begin{e}x\end{e}'),
        contains('unknownEnvironment'),
      );
    });
  });

  group('B7 xparse', () {
    test('argument types', () {
      same(
        r'\NewDocumentCommand{\foo}{s o m O{d} t+ r() D<>{z} e{^_}}'
            r'{[\IfBooleanTF{#1}{S}{N}][\IfValueTF{#2}{#2}{-}][#3][#4]'
            r'[\IfBooleanT{#5}{P}][#6][#7][\IfValueT{#8}{u#8}]'
            r'[\IfNoValueTF{#9}{n}{#9}]}'
            r'\foo*[o]{m}+(r)^v',
        '[S][o][m][d][P][r][z][uv][n]',
      );
      same(
        r'\NewDocumentCommand\f{m o}{\IfNoValueTF{#2}{#1}{#1#2}}\f{a}\f{a}[b]',
        'aab',
      );
      same(r'\NewDocumentCommand\f{E{^}{{0}}}{#1}\f\f^2', '02');
      same(r'\NewDocumentCommand\v{v}{#1}\v|a|', 'a');
      same(r'\NewDocumentCommand\f{+m}{#1}\f{x}', 'x');
    });

    test('New, Renew, Provide, Declare', () {
      expect(codes(r'\NewDocumentCommand\alpha{}{A}'), ['redefinition']);
      expect(codes(r'\RenewDocumentCommand\zz{}{A}'), ['redefinition']);
      same(r'\ProvideDocumentCommand\alpha{}{A}\alpha', r'\alpha');
      same(r'\DeclareDocumentCommand\alpha{}{A}\alpha', 'A');
      same(r'\NewExpandableDocumentCommand\e{m}{(#1)}\e{x}', '(x)');
    });

    test(r'\NewDocumentEnvironment: the end code has the arguments', () {
      same(
        r'\NewDocumentEnvironment{e}{O{x}}{\left(#1:}{:#1\right)}'
            r'\begin{e}[q]a\end{e}',
        r'\begingroup\left(q:a:q\right)\endgroup',
      );
    });
  });

  group('B9 B13 lengths', () {
    test('registers as values', () {
      same(r'\hspace{-\arraycolsep}x', r'\hspace{-5pt}x');
      same(r'\kern2\jot x', r'\kern6pt x');
      same(r'\newlength\l\setlength{\l}{2pt}\hspace{\l}', r'\hspace{2pt}');
      same(
        r'\newlength\l\setlength\l{1pt}\addtolength\l{2pt}\hspace\l',
        r'\hspace{3pt}',
      );
      same(r'\rule{\fboxrule}{1em}', r'\rule{0.4pt}{1em}');
    });

    test(r'\arraycolsep and \jot change arrays', () {
      final wide = lay(r'\begin{array}{cc}a&b\end{array}').width;
      final narrow = lay(
        r'\setlength{\arraycolsep}{1pt}\begin{array}{cc}a&b\end{array}',
      ).width;
      expect(narrow, lessThan(wide));
      final tall = lay(
        r'\setlength{\jot}{20pt}\begin{aligned}a\\b\end{aligned}',
      ).height;
      expect(
        tall,
        greaterThan(lay(r'\begin{aligned}a\\b\end{aligned}').height),
      );
      expect(
        tex(r'\setlength{\arraycolsep}{1pt}\begin{array}{c}a\end{array}'),
        contains(r'\setlength\arraycolsep{1pt}'),
      );
    });

    test(r'\fboxsep and \fboxrule change boxes', () {
      final wide = lay(r'\fbox{a}').width;
      final tight = lay(r'\setlength\fboxsep{0pt}\fbox{a}').width;
      expect(tight, lessThan(wide));
    });

    test(r'\settowidth estimates', () {
      expect(
        parseLatex(r'\newlength\w\settowidth{\w}{abcd}\hspace{\w}').errors,
        isEmpty,
      );
    });

    test(r'\raisebox{-0.5\height}', () {
      final r = parseLatex(r'\raisebox{-0.5\height}{x}');
      expect(r.errors, isEmpty);
      expect(r.dump(), contains('height=-0.5'));
      expect(tex(r'\raisebox{-0.5\height}{x}'), r'\raisebox{-0.5\height}{x}');
      expect(
        lay(r'\raisebox{-0.5\height}{X}').height,
        lessThan(lay('X').height),
      );
    });

    test('lengths keep their unit', () {
      expect(tex(r'\hspace{3cm}'), r'\hspace{3cm}');
      expect(tex(r'\kern-2mm'), r'\hspace{-2mm}');
    });
  });

  group('B11 B14 B16 fonts', () {
    test(r'\boldmath', () {
      expect(dump(r'\mbox{\boldmath$x$}'), contains('boldsymbol'));
      expect(codes(r'\boldmath x'), ['boldmathInMath']);
      same(r'\mathversion{bold}', r'\boldmath');
      expect(tex(r'\mbox{\boldmath$x$}'), contains(r'\boldmath'));
    });

    test('old switches select a whole font', () {
      final r = parseLatex(r'\text{\it a \rm b}');
      // \rm resets the shape: b sits in \textnormal.
      expect(r.dump(), contains('textnormal'));
      expect(errors(r'\text{\sl a \sc b}'), isEmpty);
    });

    test(r'\fontsize, \selectfont, \usefont', () {
      same(r'\fontsize{12}{14}\selectfont x', r'\large x');
      same(r'\fontsize{20pt}{24pt}\selectfont x', r'\huge x');
      same(r'{\Tiny x}', r'{\tiny x}');
      same(
        r'\text{\usefont{T1}{cmss}{b}{it}x}',
        r'\text{\sffamily\bfseries\itshape x}',
      );
    });
  });

  group('B12 boxes', () {
    test(r'\makebox and \framebox', () {
      same(r'\makebox{x}', r'\mbox{x}');
      same(r'\makebox[2em][l]{x}', r'\mbox{\rlap{x}\hspace{2em}}');
      same(r'\framebox{x}', r'\fbox{x}');
      expect(lay(r'\makebox[3em][r]{x}').width, closeTo(3, 0.01));
    });

    test(r'\parbox and minipage', () {
      final r = parseLatex(r'\parbox[t]{2cm}{some words}');
      expect(r.errors, isEmpty);
      final a = firstArray(r.root);
      expect(a.environment, 'minipage');
      expect(a.position, 't');
      expect(
        tex(r'\begin{minipage}{3cm}a b\end{minipage}'),
        r'\begin{minipage}{3cm} a b\end{minipage}',
      );
    });
  });

  group('B15 counters', () {
    test('setting and showing', () {
      same(
        r'\newcounter{c}\setcounter{c}{4}\stepcounter{c}'
            r'\arabic{c}\roman{c}\Roman{c}\alph{c}\Alph{c}\thec',
        '5vVeE5',
      );
      same(
        r'\setcounter{equation}{2}\addtocounter{equation}{3}\theequation',
        '5',
      );
      same(r'\newcounter{c}\setcounter{c}{2}\the\value{c}', '2');
      expect(errors(r'\arabic{nope}'), ['undefinedCounter']);
    });

    test('equation numbers follow the counter', () {
      final r = parseLatex(
        r'\setcounter{equation}{3}\begin{align}a\\b\end{align}',
      );
      final rows = firstArray(r.root).rows;
      expect(rows.map((r) => r.tag?.body.dump()), [
        contains('"4"'),
        contains('"5"'),
      ]);
      final w = parseLatex(
        r'\numberwithin{equation}{section}\setcounter{section}{2}'
        r'\begin{equation}x\end{equation}',
      );
      expect(firstArray(w.root).rows.single.tag!.body.dump(), contains('2.1'));
    });

    test('a shared table carries counters across formulas', () {
      final m = newMacroTable();
      parseLatex(r'\setcounter{equation}{7}', macros: m);
      final r = parseLatex(r'\begin{equation}x\end{equation}', macros: m);
      expect(firstArray(r.root).rows.single.tag!.body.dump(), contains('8'));
    });
  });

  group('B17 B18 column specifications', () {
    test(r'\newcolumntype and macros', () {
      same(
        r'\newcolumntype{C}{c}\begin{array}{CC}a&b\end{array}',
        r'\begin{array}{cc}a&b\end{array}',
      );
      same(
        r'\newcolumntype{P}[1]{p{#1}}\begin{array}{P{1cm}}a\end{array}',
        r'\begin{array}{p{1cm}}a\end{array}',
      );
      same(
        r'\def\cols{lr}\begin{array}{\cols}a&b\end{array}',
        r'\begin{array}{lr}a&b\end{array}',
      );
      // A type defined by itself stops (and is reported).
      expect(errors(r'\newcolumntype{C}{C}\begin{array}{C}a\end{array}'), [
        'invalidColumnSpec',
      ]);
    });

    test(r'\vline, \extracolsep, \hspace{\fill}, \stretch', () {
      expect(errors(r'\begin{array}{cc}a\vline&b\end{array}'), isEmpty);
      expect(
        errors(r'\begin{array}{@{\extracolsep{\fill}}cc}a&b\end{array}'),
        isEmpty,
      );
      same(r'a\hspace{\fill}b', r'a\hfill b');
      expect(
        RegExp('hfill').allMatches(dump(r'a\hspace{\stretch{2}}b')),
        hasLength(2),
      );
      same(r'a\hskip 0pt plus 1fil b', r'a\hfil b');
    });
  });

  group('B19 environments', () {
    test('displaymath, math, center', () {
      expect(errors(r'\begin{displaymath}x\end{displaymath}'), isEmpty);
      same(r'\begin{math}x^2\end{math}', r'\(x^2\)');
      expect(errors(r'\begin{center}a\\b\end{center}'), isEmpty);
    });
  });

  group('B20 toLatex', () {
    test('column specifications and delimiters', () {
      expect(
        tex(r'\begin{array}{c}\multicolumn{1}{@{}l}{a}\end{array}'),
        contains(r'\multicolumn{1}{@{}l}{a}'),
      );
      expect(tex(r'\left\bracevert x\right.'), contains(r'\bracevert'));
      // \arrowvert is the same delimiter as | here.
      expect(tex(r'\left\arrowvert x\right.'), contains(r'\left|'));
    });
  });

  group('B21 B22 B23', () {
    test('a number without a unit keeps the next letter', () {
      expect(errors(r'a\kern3 b+c'), ['invalidSize']);
      // At the end, `b` may still become `bp`.
      expect(errors(r'a\kern3 b'), isEmpty);
      expect(dump(r'a\kern3 b'), contains('"b"'));
      expect(dump(r'\hskip 2 x'), contains('"x"'));
      expect(dump(r'\mkern 3 y'), contains('"y"'));
    });

    test('an empty line in math', () {
      final r = parseLatex('a+b\n\nc+d');
      expect(codes('a+b\n\nc+d'), ['paragraphInMath']);
      expect(r.root.nodes.whereType<LineBreakNode>(), hasLength(1));
      expect(errors(r'a\par b'), isEmpty);
      // In a group, a space.
      same('{a\n\nb}', '{ab}');
      // In text, nothing.
      same('\\text{a\n\nb}', r'\text{a b}');
    });

    test('logos and references', () {
      for (final s in [r'\LaTeXe', r'\BibTeX', r'\pageref{x}']) {
        expect(errors(s), isEmpty, reason: s);
      }
      expect(dump(r'\text{\LaTeX\xspace is}'), contains('" is"'));
      same(r'\text{\LaTeX\xspace.}', r'\text{\LaTeX.}');
    });
  });

  group('B24 B25 B26 B27 plain TeX', () {
    test('matrices and cases', () {
      expect(
        firstArray(parseLatex(r'\matrix{a&b\cr c&d}').root).rows,
        hasLength(2),
      );
      final p = firstArray(parseLatex(r'\pmatrix{a&b\cr c&d}').root);
      expect((p.leftDelim, p.rightDelim), ('(', ')'));
      final c = firstArray(parseLatex(r'\cases{a&b\cr c&d}').root);
      expect(c.leftDelim, '{');
      expect(c.rows.first.cells.last.dump(), contains('textgroup'));
      expect(errors(r'\bordermatrix{&a&b\cr x&1&2\cr y&3&4}'), isEmpty);
      expect(tex(r'\matrix{a&b\cr c&d}'), r'\matrix{a & b \cr c & d}');
    });

    test(r'\eqalignno, \leqalignno, \displaylines', () {
      final a = firstArray(parseLatex(r'\eqalignno{a&=b&(1)\cr c&=d\cr}').root);
      expect(a.rows.first.tag, isNotNull);
      expect(a.rows.first.cells, hasLength(2));
      expect(errors(r'\leqalignno{a&=b&(1)\cr}'), isEmpty);
      expect(errors(r'\displaylines{a\cr b}'), isEmpty);
    });

    test(r'\leqno puts the number on the left', () {
      final l = lay(r'x=y\leqno(1)', display: true);
      expect(l.equationNumbers.single.left, isTrue);
      expect(l.leqno, isTrue);
      expect(lay(r'x=y\eqno(1)', display: true).leqno, isFalse);
      expect(tex(r'x=y\leqno(1)'), r'x=y\leqno (1)');
      expect(lay(r'\leqalignno{a&=b&(1)\cr}', display: true).leqno, isTrue);
    });

    test(r'\bordermatrix draws its parentheses', () {
      final plain = lay(r'\matrix{&a&b\cr x&1&2\cr y&3&4}');
      final bordered = lay(r'\bordermatrix{&a&b\cr x&1&2\cr y&3&4}');
      expect(bordered.width, greaterThan(plain.width));
    });

    test(r'\buildrel, \sb, \sp', () {
      expect(dump(r'\buildrel a\over b'), isNot(contains('frac')));
      same(r'x\sb1\sp2', 'x_1^2');
    });
  });

  group('B28 B29 B31 B32 boxes and rules', () {
    test(r'\hbox to', () {
      final r = parseLatex(r'\hbox to 3em{a\hss b}');
      expect(r.errors, isEmpty);
      expect(lay(r'\hbox to 3em{a\hss b}').width, closeTo(3, 0.01));
      expect(tex(r'\hbox to 3em{a\hss b}'), r'\hbox to 3em{a\hss b}');
      expect(errors(r'\hbox spread 1em{x}'), isEmpty);
      expect(errors(r'\hbox{a\hfilneg b\hfilll c}'), isEmpty);
      expect(
        errors(
          r'\begin{array}{p{3em}}\rightarrowfill\\\leftarrowfill\end{array}',
        ),
        isEmpty,
      );
    });

    test(r'\vbox, \vtop, \moveleft, \moveright', () {
      final v = parseLatex(r'\vbox{\hbox{a}\hbox{b}}');
      expect(firstArray(v.root).rows, hasLength(2));
      expect(firstArray(v.root).position, 'b');
      expect(
        firstArray(parseLatex(r'\vtop{\hbox{a}\hbox{b}}').root).position,
        't',
      );
      expect(errors(r'\moveleft 1em\hbox{x}\moveright2pt\hbox{y}'), isEmpty);
    });

    test(r'\vrule and \hrule', () {
      final r = parseLatex(r'\vrule height1em depth0pt width1pt');
      final rule = r.root.nodes.single as RuleNode;
      expect(rule.width, const Dimension(1, LengthUnit.pt));
      expect(rule.height, const Dimension(1, LengthUnit.em));
      expect(errors(r'\vrule \hrule'), isEmpty);
    });

    test(r'\noalign and vertical skips', () {
      final a = firstArray(
        parseLatex(r'\begin{array}{c}a\\\noalign{\hrule}b\end{array}').root,
      );
      expect(a.rows[1].linesAbove, hasLength(1));
      final s = firstArray(
        parseLatex(r'\matrix{a\cr\noalign{\vskip3pt}b}').root,
      );
      expect(s.rows[1].linesAbove.single.spaceAbove, closeTo(0.3, 1e-9));
      expect(errors(r'a\smallskip b\medskip c\bigskip d\vskip 2pt e'), isEmpty);
      expect(errors(r'\openup3pt\begin{aligned}a\\b\end{aligned}'), isEmpty);
      expect(errors(r'\matrix{\hidewidth a\cr b}'), isEmpty);
      expect(errors(r'\noalign{x}'), ['misplacedNoalign']);
    });
  });

  group('B30 B33 math parameters and characters', () {
    test('muskips', () {
      same(r'\thinmuskip=1mu a\,b', r'a\mskip1mu b');
      same(r'\mskip\thinmuskip', r'\mskip3mu');
      same(r'\kern-\nulldelimiterspace', r'\kern-1.2pt');
      expect(
        errors(r'\nonscript\mskip 3mu \mathsurround=2pt \scriptspace=1pt x'),
        isEmpty,
      );
    });

    test(r'\mathchar and its kin', () {
      same(r'\mathchar"0041', r'\mathrm{A}');
      same(r'\mathchar"0141', 'A');
      same(r'\mathchar"7141', 'A');
      expect(
        dump(
          r'\mathchar'
          "'"
          '26',
        ),
        contains('"¯"'),
      );
      expect(
        dump(
          r'\mathchar'
          "'"
          '26',
        ),
        isNot(contains('′')),
      );
      same(r'\mathchardef\m="0041 \m', r'\mathrm{A}');
      same(r'\chardef\c=65 \c', 'A');
      same(
        r'\left\delimiter"426830A x\right\delimiter"526930B',
        r'\left\langle x\right\rangle',
      );
      same(r'\mathaccent"7016 x', r'\bar x');
      same(r'\radical"270370 x', r'\sqrt x');
      expect(
        errors(r'\mathcode`\x="8000 \fam1 x {\mit\Gamma} \oldstyle 1'),
        isEmpty,
      );
    });

    test(r'\mathpalette, \oalign, \ooalign', () {
      same(
        r'\def\f#1#2{#1#2}\mathpalette\f{x}',
        r'\mathchoice{\displaystyle x}{\textstyle x}{\scriptstyle x}{\scriptscriptstyle x}',
      );
      expect(firstArray(parseLatex(r'\oalign{a\cr b}').root).position, 't');
      expect(dump(r'\ooalign{O\cr/}'), contains('overprint'));
      expect(tex(r'\ooalign{O\cr/}'), contains(r'\ooalign'));
    });
  });

  group('B34 conditionals', () {
    test('the branch taken is the only one drawn', () {
      same(r'\ifnum1<2 a\else b\fi', 'a');
      same(r'\ifnum1>2 a\else b\fi', 'b');
      same(r'\ifdim 1pt<2pt d\fi', 'd');
      same(r'\ifodd3 o\else e\fi', 'o');
      same(r'\iftrue t\else f\fi\iffalse t\else f\fi', 'tf');
      same(r'\ifx\alpha\alpha y\fi\ifx ab y\else n\fi', 'yn');
      same(r'\if aa y\fi\if ab y\else n\fi', 'yn');
      same(r'\ifcat ab y\fi', 'y');
      same(r'\ifcase 2 zero\or one\or two\else many\fi', 'two');
      same(r'\ifcase 7 zero\or one\else many\fi', 'many');
      same(r'\ifcase -1 zero\or one\else many\fi', 'many');
      same(r'\unless\ifnum 1>2 ok\fi', 'ok');
      same(r'\ifdefined\alpha d\fi\ifdefined\zzz z\else u\fi', 'du');
      same(r'\ifcsname alpha\endcsname y\else n\fi', 'y');
      same(r'\ifmmode m\else t\fi\text{\ifmmode m\else t\fi}', r'm\text{t}');
    });

    test('nested conditionals in a skipped branch', () {
      same(r'\iffalse \ifnum1=1 a\else b\fi c\else d\fi', 'd');
      same(r'\ifnum1=1 \iffalse a\else b\fi c\else d\fi', 'bc');
    });

    test(r'\newif', () {
      same(r'\newif\iffoo \footrue \iffoo T\else F\fi', 'T');
      same(r'\newif\iffoo \iffoo T\else F\fi', 'F');
    });

    test('extra \\fi and \\else are warnings', () {
      expect(codes(r'a\fi'), ['extraFi']);
      expect(codes(r'a\else b'), ['extraElse']);
    });
  });

  group('B35 names and registers', () {
    test(r'\csname, \string, \number, \romannumeral', () {
      same(r'\csname alpha\endcsname', r'\alpha');
      same(r'\expandafter\def\csname foo\endcsname{F}\foo', 'F');
      same(r'\number"1F \romannumeral 1984', '31mcmlxxxiv');
      expect(dump(r'\string\foo'), contains('"f"'));
      // An undefined \csname name means \relax.
      expect(errors(r'\csname undefined\endcsname'), isEmpty);
    });

    test(r'registers, \advance, \multiply, \divide, \the', () {
      same(r'\newcount\n \n=3 \advance\n by 2 \the\n', '5');
      same(r'\newdimen\d \d=2pt \multiply\d by 3 \the\d', '6.0pt');
      same(r'\count0=7 \divide\count0 2 \the\count0', '3');
      same(r'\dimen2=3pt \the\dimen2', '3.0pt');
      same(r'\toks0={abc}\the\toks0', 'abc');
      same(r'\the\arraycolsep', '5.0pt');
      same(r'\the\thinmuskip', '3.0mu');
      same(r'\the\fill', '0.0pt plus 1.0fill');
      same(r'{\count1=5}\the\count1', '{}0');
      same(r'{\global\count1=5}\the\count1', '{}5');
      same(r'\newcount\c \global\advance\c by 4 \the\c', '4');
    });

    test('arithmetic past the limits is an overflow, the register kept', () {
      const big = r'\count0=2147483647 ';
      expect(codes('$big\\advance\\count0 by 1'), ['arithmeticOverflow']);
      same('$big\\advance\\count0 by 1 \\the\\count0', '2147483647');
      same('$big\\advance\\count0 by -1 \\the\\count0', '2147483646');
      expect(codes(r'\count0=-2147483647 \advance\count0 -1'), [
        'arithmeticOverflow',
      ]);
      expect(codes('$big\\multiply\\count0 by 2'), ['arithmeticOverflow']);
      expect(codes(r'\dimen0=16000pt \advance\dimen0 by 1000pt'), [
        'arithmeticOverflow',
      ]);
      same(r'\dimen0=9000pt \multiply\dimen0 2 \the\dimen0', '9000.0pt');
      expect(codes(r'\count0=5 \divide\count0 by 0'), ['arithmeticOverflow']);
    });

    test(r'\numexpr, \dimexpr, \glueexpr', () {
      same(r'\the\numexpr (1+2)*3/2\relax', '5');
      same(r'\the\numexpr 7/2\relax', '4');
      same(r'\the\dimexpr 1pt*3/2\relax', '1.5pt');
      same(r'\the\glueexpr 1pt plus 2fil + 2pt\relax', '3.0pt plus 2.0fil');
      same(r'\number\numexpr 2*\numexpr 3+4\relax\relax', '14');
    });
  });

  group('B36 B37 expansion', () {
    test(r'\unexpanded, \detokenize, \protected and friends', () {
      same(r'\edef\z{\unexpanded{\alpha}}\z', r'\alpha');
      same(r'\def\a{1}\edef\z{\unexpanded{\a}}\def\a{2}\z', '2');
      expect(dump(r'\detokenize{\a b}'), contains('"a"'));
      same(r'\protected\def\p{P}\p\long\def\q{Q}\q\outer\def\r{R}\r', 'PQR');
      same(r'\global\long\def\s{S}\s', 'S');
    });

    test(r'\afterassignment, \uppercase, \lowercase, \ignorespaces', () {
      same(r'\afterassignment\alpha \def\x{1}', r'\alpha');
      same(r'\uppercase{ab\alpha}\lowercase{AB}', r'AB\alpha ab');
      same(r'\text{a\ignorespaces   b}', r'\text{ab}');
      expect(errors(r'\catcode`\@=11 \lccode`A=`a x\aftergroup\x'), isEmpty);
    });

    test(r'\loop … \repeat', () {
      same(
        r'\newcount\i \i=0 \loop \advance\i by 1 x\ifnum\i<3 \repeat',
        'xxx',
      );
    });

    test(r'\let to a brace, #{', () {
      same(r'\let\b={ \b x}', '{x}');
      same(r'\bgroup x\egroup', '{x}');
      same(r'\def\a#1#{\hbox to #1}\a 3em{x}', r'\hbox to 3em{x}');
    });

    test(r'\edef keeps \noexpand tokens expandable later', () {
      same(r'\def\a{1}\edef\b{\a\noexpand\a}\def\a{2}\b', '12');
    });
  });

  group('B38 text mode', () {
    test('thorn, discretionary hyphen, slash, inverted marks', () {
      expect(dump(r'\text{\th}'), contains('"þ"'));
      same(r'\text{a\-b}', r'\text{ab}');
      same(r'\text{a\slash b}', r'\text{a/b}');
      expect(dump(r'\text{?` !`}'), contains('"¿ ¡"'));
      expect(dump(r'\th'), contains('op'));
    });
  });

  group('B39 B40 B41 B42 leniency', () {
    test('& with no environment is an alignment', () {
      final r = parseLatex(r'a &= b \\ &= c');
      expect(r.errors, isEmpty);
      expect(codes(r'a &= b \\ &= c'), ['implicitAlignment']);
      final a = firstArray(r.root);
      expect(a.environment, 'aligned');
      expect(a.rows, hasLength(2));
      expect(firstArray(parseLatex(r'x &= 5').root).rows, hasLength(1));
      // Not inside a group.
      expect(errors(r'{a & b}'), ['misplacedAlignment']);
    });

    test('doubled backslashes', () {
      const doubled = ParseOptions(doubledBackslashes: true);
      String undoubled(String input) =>
          parseLatex(input, options: doubled).dump();
      void same(String a, String b) => expect(undoubled(a), dump(b), reason: a);
      same(r'\\frac{a}{b}', r'\frac{a}{b}');
      same(r'\\alpha + \\beta', r'\alpha+\beta');
      same(
        r'\\begin{matrix}a&b\\\\c&d\\end{matrix}',
        r'\begin{matrix}a&b\\c&d\end{matrix}',
      );
      expect(
        parseLatex(
          r'\\frac{a}{b}',
          options: doubled,
        ).diagnostics.map((d) => d.code),
        ['doubledBackslashes'],
      );
      // Off by default: `\\` is a line break, as in LaTeX.
      expect(dump(r'\\frac{a}{b}'), contains('newline'));
      expect(codes(r'\\frac{a}{b}'), isEmpty);
      // Real row breaks stay.
      expect(undoubled(r'a\\b'), contains('newline'));
      expect(undoubled(r'a\\b \alpha'), contains('newline'));
      expect(
        undoubled(r'\begin{matrix}a\\cos\end{matrix}'),
        isNot(contains('cos"')),
      );
      expect(
        firstArray(
          parseLatex(r'\begin{matrix}a\\b\end{matrix}', options: doubled).root,
        ).rows,
        hasLength(2),
      );
    });

    test('double scripts and primes', () {
      same(r"x^2'", r"{x^2}'");
      expect(codes(r"x^2'"), ['primeAfterSuperscript']);
      expect(errors(r'x^2^3'), ['doubleSuperscript']);
      same(r'x^2^3', r'{x^2}^3');
      same(r'x_1_2', r'{x_1}_2');
    });

    test(r'\* and escaped brackets', () {
      final r = parseLatex(r'a\*b');
      expect(r.errors, isEmpty);
      expect(r.dump(), isNot(contains('"*"')));
      expect(tex(r'a\*b'), r'a\*b');
      same(r'\left\[x\right\]', r'\left[x\right]');
      expect(codes(r'\left\[x\right\]'), ['escapedBracket', 'escapedBracket']);
      // \_ is LaTeX's underscore.
      expect(dump(r'\_'), contains('"_"'));
    });
  });

  group('B43 B45 B46 input', () {
    test(r'\substack x, \Tiny, control space with U+00A0', () {
      expect(errors(r'\sum_{\substack x}'), isEmpty);
      same('a\\\u00A0b', r'a\ b');
    });

    test('modifier letters as scripts', () {
      same('Aᵀ', 'A²'.replaceAll('²', 'ᵀ'));
      expect(dump('Aᵀ'), contains('sup:(row (sym text="T"'));
      expect(dump('eⁱᵖ'), contains('(sym text="i" atom="ord") (sym text="p"'));
      expect(dump('xᵅᵝ'), contains('"α"'));
      expect(dump('xₔᵦ'), contains('sub:(row (sym text="ə"'));
    });

    test('precomposed letters the fonts lack become accents', () {
      same('ẋ', 'x\u0307');
      same('ẍ', 'x\u0308');
      same('ṙ', 'r\u0307');
      expect(dump('ẋ'), contains('accent'));
    });
  });

  group('streaming', () {
    test('a command name cut off is not an error', () {
      final names = LatexCatalog.instance.allCommands;
      for (final name in names) {
        for (var i = 2; i < name.length; i++) {
          final prefix = name.substring(0, i);
          // A complete command alone may be an error (\limits); these,
          // added here, must not be: they may still grow (\divide…).
          if (names.contains(prefix) && !_kernel.contains(prefix)) continue;
          expect(
            parseLatex(prefix, options: _streaming).errors,
            isEmpty,
            reason: prefix,
          );
        }
      }
    });

    test('every prefix of these formulas parses without errors', () {
      for (final f in _examples) {
        for (var i = 1; i < f.length; i++) {
          final prefix = f.substring(0, i);
          final r = parseLatex(prefix, options: _streaming);
          expect(r.errors, isEmpty, reason: prefix);
        }
        expect(parseLatex(f).errors, isEmpty, reason: f);
      }
    });

    test('toLatex gives back a formula laid out the same', () {
      for (final f in _examples) {
        final r = parseLatex(f);
        final again = parseLatex(toLatex(r));
        expect(again.errors, isEmpty, reason: '$f\n${toLatex(r)}');
        expect(
          layoutFormula(again).width,
          closeTo(layoutFormula(r).width, 1e-6),
          reason: '$f\n${toLatex(r)}',
        );
      }
    });
  });
}

/// Commands added for the kernel and plain TeX that are prefixes of
/// others.
const _kernel = {
  r'\the', r'\if', r'\ifx', r'\or', r'\fi', r'\else', r'\divide', //
  r'\advance', r'\multiply', r'\count', r'\value', r'\string',
  r'\number', r'\csname', r'\long', r'\matrix', r'\cases', r'\sp',
  r'\sb', r'\par', r'\protect', r'\vbox', r'\hss', r'\loop',
  r'\mathchar', r'\char', r'\skip', r'\dimen', r'\toks', r'\newif',
  r'\stretch', r'\makebox', r'\fontsize', r'\arabic', r'\roman',
  r'\Roman', r'\alph', r'\Alph', r'\setlength', r'\vrule', r'\hrule',
};

const _examples = [
  r'\begin{aligned}[t]a&=b\\*[2pt]c&=d\end{aligned}',
  r'\begin{array}[b]{cc}a&b\end{array}',
  r'\ensuremath{x}+\protect\alpha',
  r'\newenvironment{two}[2][d]{(#1,#2:}{)}\begin{two}{x}y\end{two}',
  r'\NewDocumentCommand\f{s o m}{\IfBooleanTF{#1}{S}{N}\IfValueT{#2}{#2}#3}\f*[a]{b}',
  r'\setlength{\arraycolsep}{2pt}\begin{array}{cc}a&b\end{array}',
  r'\raisebox{-0.5\height}{x}',
  r'\makebox[2em][r]{x}\framebox[3em]{y}',
  r'\setcounter{equation}{3}\begin{equation}x\end{equation}',
  r'\fontsize{12}{14}\selectfont x',
  r'\newcolumntype{C}{c}\begin{array}{CC}a&b\end{array}',
  r'\matrix{a&b\cr c&d}\pmatrix{a\cr b}\cases{a&b\cr}',
  r'\eqalignno{a&=b&(1)\cr}',
  r'\hbox to 3em{a\hss b}',
  r'\vbox{\hbox{a}\hbox{b}}\vtop{\hbox{c}}',
  r'\vrule height1em depth0pt width1pt',
  r'\ifnum1<2 a\else b\fi',
  r'\newcount\n \n=3 \advance\n by 2 \the\n',
  r'\the\numexpr 1+2\relax',
  r'\csname alpha\endcsname',
  r'\mathchar"0141\mathchar'
      "'"
      '26',
  r'\left\delimiter"426830A x\right\delimiter"526930B',
  r'\text{\th ?` !`}',
  r"x^2'",
  r'\left\[x\right\]',
  r'\begin{minipage}[t]{3cm}a b\end{minipage}',
  r'\oalign{a\cr b}\ooalign{O\cr /}',
  r'\begin{array}{c}a\\\noalign{\hrule}b\\\noalign{\vskip 3pt}c\end{array}',
  r'\bordermatrix{&a&b\cr x&1&2\cr y&3&4}',
  r'\displaylines{a\cr b}',
  r'\LaTeXe\BibTeX',
  r'\thinmuskip=1mu a\,b',
  r'\setlength\fboxsep{1pt}\fbox{a}',
  r'\begin{center}a\\b\end{center}',
  r'\text{\boldmath$x$}',
];

const _streaming = ParseOptions(streaming: true);
