@TestOn('vm')
library;

import 'dart:io';
import 'dart:isolate';

import 'package:test/test.dart';

void main() {
  test('a program that used background layout still exits', () async {
    final dir = Directory.systemTemp.createTempSync('val_latex_exit_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final program = File('${dir.path}/main.dart')
      ..writeAsStringSync('''
import 'package:val_latex/val_latex.dart';

Future<void> main() async {
  final layout = await layoutInBackground(r'\\frac{a}{b}');
  print(layout.items.length);
}
''');
    final packages = (await Isolate.packageConfig)!.toFilePath();
    final process = await Process.start(Platform.resolvedExecutable, [
      '--packages=$packages',
      program.path,
    ]);
    final code = await process.exitCode.timeout(
      const Duration(seconds: 60),
      onTimeout: () {
        process.kill();
        return -1;
      },
    );
    expect(code, 0, reason: 'the process did not exit by itself');
  }, timeout: const Timeout(Duration(seconds: 90)));
}
