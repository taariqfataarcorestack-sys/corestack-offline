@TestOn('vm')
@Timeout(Duration(minutes: 3))
library;

import 'dart:io';

import 'package:test/test.dart';

/// dart2js must compile val_latex in an app that keeps the optional
/// `count` of `CharacterRange.moveNext` alive (useval/val_latex#2): see
/// test/dart2js/move_next_count.dart.
void main() {
  test('dart2js -O4 compiles val_latex with moveNext(count) in use', () {
    final out = Directory.systemTemp.createTempSync('val_latex_dart2js');
    addTearDown(() => out.deleteSync(recursive: true));
    final result = Process.runSync(Platform.resolvedExecutable, [
      'compile',
      'js',
      '-O4',
      '-o',
      '${out.path}/out.js',
      'test/dart2js/move_next_count.dart',
    ]);
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
  });

  test('lib/ has no for-in over .characters', () {
    // The pattern dart2js (Dart < 3.14) can crash on; loop with an explicit
    // iterator instead. Catches loops the compile test does not reach.
    final forIn = RegExp(r'for \((final|var)\s+\w+\s+in\s+[^)]*\.characters\)');
    final hits = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File && f.path.endsWith('.dart'))
          for (final (i, line) in f.readAsLinesSync().indexed)
            if (forIn.hasMatch(line)) '${f.path}:${i + 1}: ${line.trim()}',
    ];
    expect(hits, isEmpty);
  });
}
