import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hashlib/hashlib.dart' show XXHash64;
import 'package:Kelivo/core/services/auth/claude_cch_hash_web.dart';

void main() {
  test('matches native XXHash64 for short and multi-block payloads', () {
    for (final value in [
      '',
      'Kelivo browser OAuth request',
      List<String>.filled(100, 'payload').join(':'),
    ]) {
      final bytes = utf8.encode(value);
      final expected = const XXHash64(0x4d659218e32a3268).convert(bytes).hex();
      expect(claudeOAuthXxHash64Hex(bytes), expected);
    }
  });
}
