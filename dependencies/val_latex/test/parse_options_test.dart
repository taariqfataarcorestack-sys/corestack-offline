import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

void main() {
  test('ParseOptions compare by value', () {
    bool trustAll(TrustContext _) => true;
    ParseOptions make() => ParseOptions(
      displayMode: true,
      macros: {r'\R': r'\mathbb{R}'},
      extensions: {...LatexExtension.defaults, LatexExtension.physics},
      trustCallback: trustAll,
      physics: const PhysicsOptions(trig: false),
    );
    expect(make(), make());
    expect(make().hashCode, make().hashCode);
    expect(make(), isNot(const ParseOptions(displayMode: true)));
    expect(
      const ParseOptions(macros: {'a': 'b'}),
      isNot(const ParseOptions(macros: {'a': 'c'})),
    );
    expect(
      const ParseOptions(),
      isNot(
        const ParseOptions(
          extensions: {...LatexExtension.defaults, LatexExtension.physics},
        ),
      ),
    );
    expect(
      const ParseOptions(),
      isNot(const ParseOptions(doubledBackslashes: true)),
    );
  });

  test('withStreaming keeps every other option', () {
    const options = ParseOptions(
      maxTokens: 10,
      maxNesting: 7,
      trust: true,
      streaming: false,
      doubledBackslashes: true,
    );
    final copy = options.withStreaming(true);
    expect(copy.streaming, isTrue);
    expect(copy.maxTokens, 10);
    expect(copy.doubledBackslashes, isTrue);
    expect(copy, options.withStreaming(true));
    expect(copy.withStreaming(false), options);
  });
}
