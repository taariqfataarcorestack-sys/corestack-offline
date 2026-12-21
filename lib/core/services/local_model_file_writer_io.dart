import 'dart:io';

Future<void> writeLocalModelFile(
  String path,
  Stream<List<int>> contents,
) async {
  final file = File(path);
  final sink = file.openWrite();
  var complete = false;
  try {
    await sink.addStream(contents);
    await sink.flush();
    complete = true;
  } finally {
    try {
      await sink.close();
    } finally {
      if (!complete && await file.exists()) {
        await file.delete();
      }
    }
  }
}
