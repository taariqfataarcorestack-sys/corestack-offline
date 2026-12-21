// Compiled by dart2js_test.dart; not a test itself.
//
// Before Dart 3.14, dart2js crashed ("RangeError (length): Invalid value:
// Only valid value is 0: 1", dart-lang/sdk#51246) compiling a for-in over
// `String.characters` when anything else in the program keeps the optional
// `count` parameter of `CharacterRange.moveNext` alive — here by tearing
// off `Iterator.moveNext` and by passing `count`, as an app or one of its
// dependencies may. val_latex must compile anyway (useval/val_latex#2).
import 'package:characters/characters.dart';
import 'package:val_latex/val_latex.dart';

bool Function() _step(Iterator<Object?> it) => it.moveNext;

void main() {
  // Reaches FallbackTextShaper and the engine's split of undrawable text.
  print(renderLatex(r'\text{area in m²} + \frac{a}{b}').width);
  print(_step('ab'.characters.iterator)());
  final range = 'abcdef'.characters.iterator..moveNext(2);
  print(range.current);
}
