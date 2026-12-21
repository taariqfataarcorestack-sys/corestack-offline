import 'package:hashlib/hashlib.dart' show XXHash64;

String claudeOAuthXxHash64Hex(List<int> bytes) =>
    const XXHash64(0x4d659218e32a3268).convert(bytes).hex();
