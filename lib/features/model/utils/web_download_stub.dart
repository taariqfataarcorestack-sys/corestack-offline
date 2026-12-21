import 'dart:typed_data';

/// No-op on non-web platforms.
void triggerWebDownload(Uint8List bytes, String fileName) {}
