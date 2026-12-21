import 'dart:io';

void replaceWindowsWorkspaceDocument(String target, String staged) {
  throw UnsupportedError('Native workspace replacement is unavailable');
}

void finishWindowsWorkspaceReplacement(
  String target,
  String backup,
  int error,
) {
  throw UnsupportedError('Native workspace replacement is unavailable');
}

void ensureSessionDirectoryAccess(Directory session, Directory directory) {
  throw UnsupportedError('Native workspace permissions are unavailable');
}

void copyWorkspaceFileExclusively(String source, String target) {
  throw UnsupportedError('Native workspace file operations are unavailable');
}

bool canWriteWorkspaceFile(File file) => false;

void setWorkspaceFilePermissions(
  String path, {
  String? source,
  int mode = 0x180,
}) {
  // Browser-managed storage does not expose POSIX permission bits.
}
