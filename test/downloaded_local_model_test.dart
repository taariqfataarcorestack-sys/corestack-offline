import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/models/downloaded_local_model.dart';

void main() {
  test('Hugging Face model metadata restores a runnable source', () {
    const model = DownloadedLocalModel(
      repositoryId: 'owner/repo',
      filePath: 'quantized/model.gguf',
      displayName: 'Model Q4',
    );

    final restored = DownloadedLocalModel.fromJson(model.toJson());

    expect(restored.id, 'owner/repo/quantized/model.gguf');
    expect(restored.displayName, 'Model Q4');
    expect(restored.source.repoId, 'owner/repo');
    expect(restored.source.filePath, 'quantized/model.gguf');
  });

  test('a manually selected file persists its local path', () {
    const model = DownloadedLocalModel(
      localPath: r'C:\models\assistant.gguf',
      displayName: 'assistant.gguf',
    );

    final restored = DownloadedLocalModel.fromJson(model.toJson());

    expect(restored.id, r'local:C:\models\assistant.gguf');
    expect(restored.source.path, r'C:\models\assistant.gguf');
  });

  test('rejects incomplete or conflicting source metadata', () {
    expect(
      () => DownloadedLocalModel.fromJson({
        'repositoryId': 'owner/repo',
        'displayName': 'Model',
      }),
      throwsFormatException,
    );
    expect(
      () => DownloadedLocalModel.fromJson({
        'repositoryId': 'owner/repo',
        'filePath': 'model.gguf',
        'localPath': r'C:\models\model.gguf',
        'displayName': 'Model',
      }),
      throwsFormatException,
    );
  });
}
