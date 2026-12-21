import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:Kelivo/core/services/local_model_storage.dart';

void main() {
  late Directory root;
  late LocalModelStorage storage;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('kelivo-local-models-');
    storage = LocalModelStorage(appDataPathProvider: () async => root.path);
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  test(
    'download destination is persistent and contained in model storage',
    () async {
      final path = await storage.downloadPath(
        repositoryId: 'owner/repo',
        filePath: 'quantized/model.gguf',
      );

      expect(
        path,
        p.join(
          root.path,
          'local_models',
          'owner',
          'repo',
          'quantized',
          'model.gguf',
        ),
      );
      expect(p.isWithin(p.join(root.path, 'local_models'), path), isTrue);
      expect(await Directory(p.dirname(path)).exists(), isTrue);
    },
  );

  test('download destination cannot escape model storage', () async {
    final path = await storage.downloadPath(
      repositoryId: 'owner/repo',
      filePath: '../../outside/model.gguf',
    );

    expect(p.isWithin(p.join(root.path, 'local_models'), path), isTrue);
  });

  test('picked model is copied out of the temporary source location', () async {
    final source = File(p.join(root.path, 'picker-cache.gguf'));
    await source.writeAsString('model contents');

    final path = await storage.copyPickedFile(
      sourcePath: source.path,
      displayName: 'assistant.gguf',
    );

    expect(path, isNot(source.path));
    expect(
      path,
      contains(
        '${p.separator}local_models${p.separator}imported${p.separator}',
      ),
    );
    expect(await File(path).readAsString(), 'model contents');
  });
}
