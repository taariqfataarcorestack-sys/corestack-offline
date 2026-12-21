class LocalModelStorage {
  LocalModelStorage({Future<String> Function()? appDataPathProvider});

  static final instance = LocalModelStorage();

  Future<String> downloadPath({
    required String repositoryId,
    required String filePath,
  }) => throw UnsupportedError('Local model files require native storage.');

  Future<String> copyPickedFile({
    required String sourcePath,
    required String displayName,
  }) => throw UnsupportedError('Local model files require native storage.');
}
