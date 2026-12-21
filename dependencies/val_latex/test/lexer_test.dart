import 'package:test/test.dart';
import 'package:val_latex/advanced.dart';
import 'package:val_latex/val_latex.dart';

List<String> texts(String input) =>
    Lexer(input).tokenize().map((t) => t.text).toList();

List<TokenKind> kinds(String input) =>
    Lexer(input).tokenize().map((t) => t.kind).toList();

void main() {
  group('control sequences', () {
    test('control words drop the spaces after them', () {
      expect(texts(r'\alpha  x'), [r'\alpha', 'x']);
      expect(kinds(r'\alpha x'), [TokenKind.controlWord, TokenKind.character]);
    });

    test('control symbols keep following spaces', () {
      expect(texts(r'\, x'), [r'\,', ' ', 'x']);
      expect(kinds(r'\,'), [TokenKind.controlSymbol]);
    });

    test('a backslash before a space, tab or line end is a control space', () {
      // As TeX reads it: the blanks after it are skipped, over at most one
      // line end.
      for (final s in ['a\\ b', 'a\\\nb', 'a\\\tb', 'a\\\r\nb', 'a\\  \n  b']) {
        expect(texts(s), ['a', r'\ ', 'b'], reason: s);
        expect(parseLatex(s).errors, isEmpty, reason: s);
      }
      // Only one line end: a blank line after it is still a space.
      expect(texts('a\\\n\nb'), ['a', r'\ ', ' ', 'b']);
    });

    test('@ is a letter in control words', () {
      expect(texts(r'\tag@literal x'), [r'\tag@literal', 'x']);
    });

    test('a lone backslash at the end is a control word', () {
      final t = Lexer(r'x\').tokenize().last;
      expect(t.text, r'\');
      expect(t.kind, TokenKind.controlWord);
    });

    test('spans cover the name but not the dropped spaces', () {
      final t = Lexer(r'\frac  ').tokenize().single;
      expect(t.span, const SourceSpan(0, 5));
    });
  });

  group('whitespace and comments', () {
    test('whitespace runs collapse', () {
      expect(texts('a \t\n b'), ['a', ' ', 'b']);
    });

    test('comments run to end of line and eat the next indentation', () {
      expect(texts('a% note\n   b'), ['a', 'b']);
      expect(texts('a %note'), ['a', ' ']);
    });
  });

  group('grapheme clusters', () {
    test('Arabic letters keep their harakat', () {
      // بَ = BEH + FATHA
      expect(texts('بَت'), ['بَ', 'ت']);
    });

    test('Bengali conjunct parts stay in their clusters', () {
      final tokens = texts('ক্ষ');
      expect(tokens.join(), 'ক্ষ');
      expect(tokens.length, lessThan(3));
    });

    test('emoji ZWJ sequences are one token', () {
      expect(texts('👨‍👩‍👧'), ['👨‍👩‍👧']);
    });

    test('Latin base plus combining accent is one token', () {
      expect(texts('éx'), ['é', 'x']);
    });

    test('a cluster never swallows TeX specials', () {
      expect(texts('a{'), ['a', '{']);
    });
  });

  group(r'\verb', () {
    test('reads to the matching delimiter', () {
      final t = Lexer(r'\verb|a\b| x').tokenize().first;
      expect(t.kind, TokenKind.verb);
      expect(t.text, r'\verb|a\b|');
    });

    test('starred form', () {
      expect(Lexer(r'\verb*+a b+').tokenize().first.text, r'\verb*+a b+');
    });

    test('unterminated is marked incomplete', () {
      final t = Lexer(r'\verb|abc').tokenize().single;
      expect(t.incomplete, isTrue);
    });
  });

  group('SourceText', () {
    test('CRLF and CR become LF with offsets mapped back', () {
      final s = SourceText('a\r\nb\rc');
      expect(s.text, 'a\nb\nc');
      expect(s.originalOffset(2), 3); // b
      expect(s.originalOffset(4), 5); // c
      expect(s.originalSpan(const SourceSpan(2, 3)), const SourceSpan(3, 4));
    });

    test('text without CR is unchanged', () {
      final s = SourceText('abc');
      expect(identical(s.text, s.original), isTrue);
      expect(s.originalOffset(2), 2);
    });
  });
}
