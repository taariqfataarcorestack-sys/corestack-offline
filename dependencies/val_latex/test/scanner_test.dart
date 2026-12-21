import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

List<String> scan(String s, {bool streaming = false, bool markdown = true}) =>
    MathScanner(
      streaming: streaming,
      markdown: markdown,
    ).scan(s).map((e) => e.toString()).toList();

void main() {
  test('inline and display delimiters', () {
    expect(scan(r'a $x^2$ b'), ['Text(a )', 'Math(inline: x^2)', 'Text( b)']);
    expect(scan(r'$$\sum$$'), [r'Math(display: \sum)']);
    expect(scan(r'\(x\) and \[y\]'), [
      'Math(inline: x)',
      'Text( and )',
      'Math(display: y)',
    ]);
  });

  test('prices are not math', () {
    expect(scan(r'It costs $5 and $10.'), [r'Text(It costs $5 and $10.)']);
    expect(scan(r'$5'), [r'Text($5)']);
    expect(scan(r'from $ 3 to $ 4'), [r'Text(from $ 3 to $ 4)']);
  });

  test('escaped dollars', () {
    expect(scan(r'\$ and $x$'), [r'Text($ and )', 'Math(inline: x)']);
  });

  test('braces and escapes inside math', () {
    expect(scan(r'$\text{a $b$ c}$'), [r'Math(inline: \text{a $b$ c})']);
    expect(scan(r'$\$x$'), [r'Math(inline: \$x)']);
  });

  test('environments without delimiters', () {
    expect(scan(r'see \begin{align} a &= b \end{align} ok'), [
      'Text(see )',
      r'Math(display: \begin{align} a &= b \end{align})',
      'Text( ok)',
    ]);
    expect(scan(r'\begin{figure}x\end{figure}'), [
      r'Text(\begin{figure}x\end{figure})',
    ]);
  });

  test('code spans and fences are left alone', () {
    expect(scan(r'`$x$` and $y$'), [r'Text(`$x$` and )', 'Math(inline: y)']);
    expect(scan('```\n\$x\$\n```'), ['Text(```\\n\$x\$\\n```)']);
    expect(scan(r'`$x$`', markdown: false), [
      'Text(`)',
      'Math(inline: x)',
      'Text(`)',
    ]);
  });

  test('inline math does not cross a blank line', () {
    expect(scan('\$a\n\nb\$'), ['Text(\$a\\n\\nb\$)']);
  });

  group('streaming', () {
    test('an open formula at the end is incomplete math', () {
      expect(scan(r'Let $x^', streaming: true), [
        'Text(Let )',
        'Math(inline, open: x^)',
      ]);
      expect(scan(r'$$\frac{a}', streaming: true), [
        r'Math(display, open: \frac{a})',
      ]);
      expect(scan(r'see \begin{align} a &=', streaming: true), [
        'Text(see )',
        r'Math(display, open: \begin{align} a &=)',
      ]);
    });

    test('prices stay text while streaming', () {
      expect(scan(r'It costs $5', streaming: true), [r'Text(It costs $5)']);
      expect(scan(r'It costs $5 and $10.', streaming: true), [
        r'Text(It costs $5 and $10.)',
      ]);
    });

    test('a dangling dollar is withheld', () {
      expect(scan(r'Price: $', streaming: true), [
        'Text(Price: )',
        'Math(inline, open: )',
      ]);
    });

    test('without streaming an open formula stays text', () {
      expect(scan(r'Let $x^'), [r'Text(Let $x^)']);
    });

    test('segments stay stable as text streams in', () {
      const full = r'Energy $E=mc^2$ and $$\int_0^1 x\,dx$$ done';
      final finalMath = const MathScanner(
        streaming: true,
      ).scan(full).whereType<MathSegment>().map((m) => m.tex).toList();
      for (var i = 1; i <= full.length; i++) {
        final segs = const MathScanner(
          streaming: true,
        ).scan(full.substring(0, i));
        for (final m in segs.whereType<MathSegment>().where(
          (m) => m.complete,
        )) {
          expect(finalMath, contains(m.tex));
        }
      }
    });
  });

  test('spans cover the source', () {
    const s = r'a $x$ b';
    final segs = const MathScanner().scan(s);
    expect(segs[1].span.textOf(s), r'$x$');
  });

  group('unclosed openers take linear time', () {
    double millis(MathScanner scanner, String text) {
      var best = double.infinity;
      for (var i = 0; i < 3; i++) {
        final watch = Stopwatch()..start();
        scanner.scan(text);
        final ms = watch.elapsedMicroseconds / 1000;
        if (ms < best) best = ms;
      }
      return best;
    }

    for (final unit in [
      r'\(',
      r'\[',
      r'\\(',
      r'\\[',
      r'$',
      r'$$',
      r'$a ',
      r'\begin{equation}',
      r'\begin{align} x ',
    ]) {
      for (final streaming in [false, true]) {
        test('$unit (streaming: $streaming)', () {
          final scanner = MathScanner(streaming: streaming);
          final small = millis(scanner, unit * 2000);
          final large = millis(scanner, unit * 8000);
          // Linear time grows 4 times; quadratic, 16.
          expect(
            large < 50 || large < small * 8,
            isTrue,
            reason: '$small → $large ms',
          );
        });
      }
    }
  });
}
