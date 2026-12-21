import 'dart:io';

import 'package:Kelivo/shared/utils/save_file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _UnbufferedFile implements File {
  _UnbufferedFile(this.file);

  final File file;

  @override
  String get path => file.path;

  @override
  Future<File> copy(String newPath) => file.copy(newPath);

  @override
  Future<Uint8List> readAsBytes() => throw StateError('Whole-file read');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('app.file_save');
  late Directory temp;
  late File source;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('save_file_picker_test_');
    source = await File(p.join(temp.path, '报告.txt')).writeAsString('hello 世界');
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
  });

  tearDown(() async {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await temp.delete(recursive: true);
  });

  test('Android exports an existing file without reading its bytes', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          expect(call.method, 'saveFileFromPath');
          expect(call.arguments, {
            'sourcePath': source.path,
            'fileName': '报告.txt',
          });
          return true;
        });

    expect(
      await saveHostFileWithPicker(file: _UnbufferedFile(source)),
      '报告.txt',
    );
    expect(await source.readAsString(), 'hello 世界');
  });

  test('Android cancellation does not modify the source', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => false);

    expect(await saveHostFileWithPicker(file: _UnbufferedFile(source)), isNull);
    expect(await source.readAsString(), 'hello 世界');
  });

  test('Android preserves a caller-supplied filename', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          expect(call.arguments, {
            'sourcePath': source.path,
            'fileName': 'renamed.txt',
          });
          return true;
        });

    expect(
      await saveHostFileWithPicker(
        file: _UnbufferedFile(source),
        fileName: 'renamed.txt',
      ),
      'renamed.txt',
    );
    expect(await source.readAsString(), 'hello 世界');
  });
}
