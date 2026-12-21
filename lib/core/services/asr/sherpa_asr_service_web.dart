import 'dart:io';
import 'dart:typed_data';

import 'sherpa_model_manager.dart';

final class SherpaAsrService {
  SherpaAsrService({SherpaModelManager? modelManager, this.numThreads = 2})
    : modelManager = modelManager ?? SherpaModelManager() {
    if (numThreads <= 0) {
      throw ArgumentError.value(numThreads, 'numThreads', 'Must be positive');
    }
  }

  final SherpaModelManager modelManager;
  final int numThreads;

  Future<String> transcribePcm16({
    required String modelId,
    required Uint8List pcm16,
    required int sampleRate,
    String language = 'auto',
    Directory? modelDirectory,
    String? modelDirectoryPath,
  }) => Future.error(
    UnsupportedError(
      'Sherpa-ONNX speech recognition requires a native runtime',
    ),
  );

  static Float32List pcm16ToFloat32(Uint8List pcm16) {
    if (pcm16.length.isOdd) {
      throw const FormatException('PCM16 data must contain complete samples');
    }
    final data = ByteData.sublistView(pcm16);
    final samples = Float32List(pcm16.length ~/ 2);
    for (var index = 0; index < samples.length; index++) {
      samples[index] =
          data.getInt16(index * 2, Endian.little).toDouble() / 32768.0;
    }
    return samples;
  }

  static Uint8List? preparePcm16ForRecognition(
    Uint8List pcm16, {
    required int sampleRate,
  }) => pcm16;
}

typedef SherpaOnnxAsrService = SherpaAsrService;
