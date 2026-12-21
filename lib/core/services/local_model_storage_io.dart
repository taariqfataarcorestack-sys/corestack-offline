import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../utils/app_directories.dart';

class LocalModelStorage {
  LocalModelStorage({Future<String> Function()? appDataPathProvider})
    : _appDataPathProvider = appDataPathProvider ?? _getAppDataDirectoryPath;

  static final instance = LocalModelStorage();

  final Future<String> Function() _appDataPathProvider;

  Future<String> downloadPath({
    required String repositoryId,
    required String filePath,
  }) async {
    final repositorySegments = _safePathSegments(repositoryId);
    final fileSegments = _safePathSegments(filePath);
    if (repositorySegments.isEmpty || fileSegments.isEmpty) {
      throw ArgumentError('A repository and file path are required.');
    }
    final segments = [...repositorySegments, ...fileSegments];

    final modelsRoot = await _modelsRoot();
    final destination = p.normalize(p.joinAll([modelsRoot, ...segments]));
    if (!p.isWithin(p.normalize(modelsRoot), destination)) {
      throw ArgumentError('The model path must remain inside local storage.');
    }
    await Directory(p.dirname(destination)).create(recursive: true);
    return destination;
  }

  Future<String> copyPickedFile({
    required String sourcePath,
    required String displayName,
  }) async {
    final fileNameParts = _safePathSegments(displayName);
    final fileName = fileNameParts.isEmpty ? 'model.gguf' : fileNameParts.last;
    final importedDirectory = Directory(
      p.join(await _modelsRoot(), 'imported'),
    );
    await importedDirectory.create(recursive: true);
    final destination = p.join(
      importedDirectory.path,
      '${const Uuid().v4()}_$fileName',
    );

    try {
      await File(sourcePath).copy(destination);
    } catch (_) {
      final partialFile = File(destination);
      if (await partialFile.exists()) await partialFile.delete();
      rethrow;
    }
    return destination;
  }

  Future<String> _modelsRoot() async {
    final root = p.join(await _appDataPathProvider(), 'local_models');
    await Directory(root).create(recursive: true);
    return root;
  }

  static Future<String> _getAppDataDirectoryPath() async =>
      (await AppDirectories.getAppDataDirectory()).path;

  static List<String> _safePathSegments(String value) => value
      .split(RegExp(r'[/\\]+'))
      .where(
        (segment) => segment.isNotEmpty && segment != '.' && segment != '..',
      )
      .map((segment) => segment.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_'))
      .toList(growable: false);
}
