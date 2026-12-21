import 'dart:io';

final class WindowsDataDirectory {
  WindowsDataDirectory._();

  static final Future<WindowsDataDirectory> instance = Future.value(
    WindowsDataDirectory._(),
  );

  Directory get directory => Directory('browser');
}
