// The numbers and speech the company website's val_latex page shows, from the
// engine itself: how many commands and environments it knows, and what
// `toSpeech` says for each formula in formulas.json (beside this file), at
// every verbosity.
//
//   dart run tool/site/data.dart > out.json
//
// The website's `npm run product-assets` runs this; nothing here is typed by
// hand on the page.
import 'dart:convert';
import 'dart:io';

import 'package:val_latex/val_latex.dart';

void main() {
  final here = File.fromUri(Platform.script).parent;
  final spec =
      jsonDecode(File('${here.path}/formulas.json').readAsStringSync())
          as Map<String, Object?>;
  final catalog = LatexCatalog.instance;
  final formulas = [
    for (final f in (spec['formulas']! as List).cast<Map<String, Object?>>())
      {
        'id': f['id'],
        'label': f['label'],
        'tex': f['tex'],
        'speech': {
          for (final v in SpeechVerbosity.values)
            v.name: toSpeech(parseLatex(f['tex']! as String), verbosity: v),
        },
      },
  ];
  stdout.writeln(
    const JsonEncoder.withIndent('  ').convert({
      'commands': catalog.allCommands.length,
      'environments': catalog.environments.length,
      'formulas': formulas,
    }),
  );
}
