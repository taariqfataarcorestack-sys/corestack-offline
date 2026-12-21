@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:val_latex/val_latex.dart';

void main() {
  test('the notices match third_party/ and THIRD_PARTY_NOTICES.md '
      '(just notices)', () {
    final listed =
        (jsonDecode(File('third_party/notices.json').readAsStringSync())
                as List)
            .cast<Map<String, Object?>>();
    final md = File('THIRD_PARTY_NOTICES.md').readAsStringSync();
    expect(valLatexNotices.map((n) => n.name), [
      for (final e in listed) e['name'],
    ]);
    for (final (i, e) in listed.indexed) {
      final text = File(
        'third_party/${e['file']}',
      ).readAsStringSync().trimRight();
      expect(valLatexNotices[i].usedFor, e['usedFor']);
      expect(valLatexNotices[i].text, text);
      expect(md, contains(text));
    }
  });
}
