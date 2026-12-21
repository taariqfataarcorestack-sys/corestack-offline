import 'package:test/test.dart';
import 'package:val_latex/advanced.dart';
import 'package:val_latex/val_latex.dart';

void main() {
  test('the shared symbol tables cannot be changed', () {
    expect(
      () => LatexCatalog.instance.textSymbols[r'\textdagger'] = 'x',
      throwsUnsupportedError,
    );
    expect(() => mathSymbols.remove(r'\alpha'), throwsUnsupportedError);
    expect(() => textSymbols.clear(), throwsUnsupportedError);
    expect(() => accents.remove(r'\hat'), throwsUnsupportedError);
    expect(parseLatex(r'\alpha \text{\textdagger}').hasErrors, isFalse);
  });
}
