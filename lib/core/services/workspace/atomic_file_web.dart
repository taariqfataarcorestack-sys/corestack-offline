Future<void> publishNewFileAtomically(String source, String target) =>
    Future.error(
      UnsupportedError('Native workspace file publication is unavailable'),
    );

void publishFileAtomicallySync(
  String source,
  String target, {
  bool replace = false,
}) {
  throw UnsupportedError('Native workspace file publication is unavailable');
}
