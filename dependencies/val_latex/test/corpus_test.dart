@TestOn('vm')
library;

import 'dart:io';

import 'package:test/test.dart';

import 'corpus/corpus.dart';

void main() {
  test('corpus.dart is up to date (just corpus)', () {
    final lines = File('test/corpus/coverage.txt')
        .readAsLinesSync()
        .where((l) => l.trim().isNotEmpty && !l.startsWith('#'))
        .toList();
    expect(corpus, lines);
  });
}
