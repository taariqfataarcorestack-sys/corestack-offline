import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../core/services/native_file_save.dart';

/// Saves an existing file without loading its contents into Dart memory.
/// Returns the destination URI, the suggested name on Android, or null when
/// the picker is cancelled.
Future<String?> saveHostFileWithPicker({
  required File file,
  String? fileName,
  String? dialogTitle,
}) async {
  final name = fileName ?? p.basename(file.path);
  final platform = defaultTargetPlatform;
  if (platform == TargetPlatform.android) {
    final saved = await NativeFileSave.saveFileFromPath(
      sourcePath: file.path,
      fileName: name,
    );
    return saved ? name : null;
  }

  final uri = FilePicker.supportsSaveFileFromStream
      ? await FilePicker.saveFileFromStream(
          fileName: name,
          dialogTitle: dialogTitle,
          data: file.openRead().map((chunk) => Uint8List.fromList(chunk)),
        )
      : await FilePicker.saveFile(
          fileName: name,
          dialogTitle: dialogTitle,
          bytes: await file.readAsBytes(),
        );
  return uri?.toString();
}
