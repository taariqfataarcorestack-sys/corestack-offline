import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show debugPrint, defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import '../utils/web_download_stub.dart'
    if (dart.library.html) '../utils/web_download_web.dart';

import '../../../core/models/downloaded_local_model.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/services/api/local_model_runtime.dart';
import '../../../core/services/local_model_storage.dart';
import '../../../core/services/local_model_file_writer.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/responsive/screen_type_helper.dart';

class LocalModelsPage extends StatefulWidget {
  const LocalModelsPage({super.key});

  @override
  State<LocalModelsPage> createState() => _LocalModelsPageState();
}

class _LocalModelsPageState extends State<LocalModelsPage> {
  static const _recommendedModelRamFraction = 0.4;
  static const _bytesPerGigabyte = 1024 * 1024 * 1024;

  static const _smokeTestModel = DownloadedLocalModel(
    repositoryId: 'unsloth/SmolLM2-135M-Instruct-GGUF',
    filePath: 'SmolLM2-135M-Instruct-Q2_K.gguf',
    displayName: 'SmolLM2-135M-Instruct-Q2_K.gguf',
  );

  final _runtime = LocalModelRuntime.instance;
  final _searchController = TextEditingController();
  final _messageController = TextEditingController();
  final _messages = <({bool fromUser, String text})>[];
  http.Client? _downloadClient;
  List<_HuggingFaceModel> _results = const [];
  double? _downloadProgress;
  int? _physicalRamBytes;
  ({int tokens, double tokensPerSecond})? _benchmarkResult;
  String? _benchmarkModelName;
  String? _benchmarkModelId;
  String? _error;
  bool _searching = false;
  bool _loadingModel = false;
  bool _generating = false;
  bool _benchmarking = false;
  String? _loadingSource;

  bool get _usesManagedModelFiles =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  AppLocalizations get _l10n => AppLocalizations.of(context)!;

  @override
  void initState() {
    super.initState();
    _runtime.addListener(_onRuntimeChanged);
    _benchmarkModelId = _runtime.loadedModel?.id;
    _readDeviceMemory();
  }

  void _onRuntimeChanged() {
    if (!mounted) return;
    final modelId = _runtime.loadedModel?.id;
    if (modelId != _benchmarkModelId) {
      _benchmarkModelId = modelId;
      _benchmarkModelName = null;
      _benchmarkResult = null;
    }
    setState(() {});
  }

  Future<void> _readDeviceMemory() async {
    try {
      final info = await DeviceInfoPlugin().deviceInfo;
      final bytes = switch (info) {
        AndroidDeviceInfo() => info.physicalRamSize,
        WebBrowserInfo() when info.deviceMemory != null =>
          (info.deviceMemory! * _bytesPerGigabyte).round(),
        _ => null,
      };
      if (mounted) setState(() => _physicalRamBytes = bytes);
    } catch (error) {
      debugPrint('[LocalModelBenchmark] device memory read failed: $error');
      if (mounted) setState(() => _physicalRamBytes = null);
    }
  }

  int? get _recommendedModelFileBytes => _physicalRamBytes == null
      ? null
      : (_physicalRamBytes! * _recommendedModelRamFraction).round();

  String _formatGigabytes(int bytes) =>
      (bytes / _bytesPerGigabyte).toStringAsFixed(1);

  Future<void> _runBenchmark() async {
    final model = _runtime.loadedModel;
    if (model == null || _runtime.isBusy || _benchmarking) return;
    setState(() {
      _benchmarking = true;
      _benchmarkModelName = model.displayName;
      _benchmarkResult = null;
      _error = null;
    });
    try {
      final result = await _runtime.benchmarkCurrentModel();
      if (mounted) setState(() => _benchmarkResult = result);
    } catch (error) {
      if (mounted) {
        setState(() => _error = _l10n.localModelsPageBenchmarkFailed('$error'));
      }
    } finally {
      if (mounted) setState(() => _benchmarking = false);
    }
  }

  Future<void> _search() async {
    final query = _searchController.text.trim();
    if (query.isEmpty || _searching) return;
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final uri = Uri.https('huggingface.co', '/api/models', {
        'search': '$query gguf',
        'sort': 'downloads',
        'direction': '-1',
        'limit': '20',
      });
      final response = await http.get(
        uri,
        headers: const {'Accept': 'application/json'},
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Hugging Face returned HTTP ${response.statusCode}.');
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! List) {
        throw const FormatException(
          'Hugging Face returned an invalid model list.',
        );
      }
      final models = decoded
          .whereType<Map<String, dynamic>>()
          .map(_HuggingFaceModel.fromJson)
          .where((model) => model.isGguf);
      if (mounted) setState(() => _results = models.toList(growable: false));
    } catch (error) {
      if (mounted) {
        setState(() => _error = _l10n.localModelsPageSearchFailed('$error'));
      }
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _showModelFiles(_HuggingFaceModel model) async {
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final uri = Uri.https(
        'huggingface.co',
        '/api/models/${model.id}/tree/main',
        {'recursive': 'true', 'expand': 'true'},
      );
      final response = await http.get(
        uri,
        headers: const {'Accept': 'application/json'},
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Hugging Face returned HTTP ${response.statusCode}.');
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! List) {
        throw const FormatException(
          'Hugging Face returned an invalid file list.',
        );
      }
      final files = decoded
          .whereType<Map<String, dynamic>>()
          .map(
            (value) => _HuggingFaceFile.fromJson(
              value,
              sizeUnavailableLabel: _l10n.localModelsPageSizeUnavailable,
            ),
          )
          .where((file) => file.isRunnable)
          .toList(growable: false);
      if (!mounted) return;
      if (files.isEmpty) {
        setState(() => _error = _l10n.localModelsPageNoFiles(model.id));
        return;
      }
      final selected = await _selectModelFile(model, files);
      if (selected != null && mounted) {
        final downloadedModel = await _downloadModelFile(model, selected);
        if (downloadedModel != null && mounted) {
          await context.read<SettingsProvider>().registerDownloadedLocalModel(
            downloadedModel,
          );
          await _loadModel(downloadedModel);
        }
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = _l10n.localModelsPageFileListFailed('$error'));
      }
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _pickLocalModelFile() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['gguf', 'litertlm'],
      );
      if (file == null || !mounted) return;
      final path = file.path;
      if (path == null || path.isEmpty) {
        throw StateError(
          'This platform did not provide a persistent model-file path.',
        );
      }
      final localPath = _usesManagedModelFiles
          ? await LocalModelStorage.instance.copyPickedFile(
              sourcePath: path,
              displayName: file.name,
            )
          : path!;
      if (!mounted) return;
      final model = DownloadedLocalModel(
        localPath: localPath,
        displayName: file.name,
      );
      await context.read<SettingsProvider>().registerDownloadedLocalModel(
        model,
      );
      await _loadModel(model);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = _l10n.localModelsPageLoadFailed(
            _l10n.localModelsPageChooseFile,
            '$error',
          ),
        );
      }
    }
  }

  Future<DownloadedLocalModel?> _downloadModelFile(
    _HuggingFaceModel model,
    _HuggingFaceFile file,
  ) async {
    final fileName = file.path.split('/').last;
    final uri = Uri(
      scheme: 'https',
      host: 'huggingface.co',
      pathSegments: [
        ...model.id.split('/'),
        'resolve',
        'main',
        ...file.path.split('/'),
      ],
      queryParameters: const {'download': 'true'},
    );
    setState(() {
      _loadingModel = true;
      _loadingSource = fileName;
      _downloadProgress = 0;
      _error = null;
    });
    debugPrint(
      '[LocalChatTrace] local model download start '
      'repository=${jsonEncode(model.id)} file=${jsonEncode(file.path)} '
      'managedStorage=$_usesManagedModelFiles',
    );
    try {
      final path = kIsWeb
          ? null
          : _usesManagedModelFiles
          ? await LocalModelStorage.instance.downloadPath(
              repositoryId: model.id,
              filePath: file.path,
            )
          : null;
      if (!kIsWeb && (path == null || path.isEmpty)) return null;
      if (!mounted) return null;

      final client = http.Client();
      _downloadClient = client;
      final response = await client.send(http.Request('GET', uri));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Hugging Face returned HTTP ${response.statusCode}.');
      }
      final totalBytes = response.contentLength ?? file.size;
      var receivedBytes = 0;
      Stream<List<int>> trackProgress(Stream<List<int>> source) async* {
        await for (final chunk in source) {
          receivedBytes += chunk.length;
          if (mounted) {
            setState(
              () => _downloadProgress = totalBytes > 0
                  ? receivedBytes / totalBytes
                  : null,
            );
          }
          yield chunk;
        }
      }

      if (kIsWeb) {
        // Collect chunks then trigger a browser anchor-blob download.
        final chunks = <int>[];
        await for (final chunk in trackProgress(response.stream)) {
          chunks.addAll(chunk);
        }
        triggerWebDownload(Uint8List.fromList(chunks), fileName);
        return DownloadedLocalModel(
          repositoryId: model.id,
          filePath: file.path,
          displayName: fileName,
        );
      }

      if (path == null || path.isEmpty) return null;
      await writeLocalModelFile(path, trackProgress(response.stream));
      debugPrint(
        '[LocalChatTrace] local model download success '
        'repository=${jsonEncode(model.id)} file=${jsonEncode(file.path)} '
        'bytes=$receivedBytes managedStorage=$_usesManagedModelFiles',
      );
      return DownloadedLocalModel(localPath: path, displayName: fileName);
    } catch (error) {
      debugPrint(
        '[LocalChatTrace] local model download failed '
        'repository=${jsonEncode(model.id)} file=${jsonEncode(file.path)} '
        'error=$error',
      );
      if (mounted) {
        setState(
          () => _error = _l10n.localModelsPageLoadFailed(fileName, '$error'),
        );
      }
      return null;
    } finally {
      _downloadClient?.close();
      _downloadClient = null;
      if (mounted) {
        setState(() {
          _loadingModel = false;
          _loadingSource = null;
        });
      }
    }
  }

  Future<void> _downloadAndLoadSmokeTestModel() async {
    final model = _HuggingFaceModel(
      id: _smokeTestModel.repositoryId!,
      downloads: 0,
      isGguf: true,
    );
    final file = _HuggingFaceFile(
      path: _smokeTestModel.filePath!,
      size: 0,
      sizeUnavailableLabel: _l10n.localModelsPageSizeUnavailable,
    );
    final downloadedModel = await _downloadModelFile(model, file);
    if (downloadedModel == null || !mounted) return;
    await _loadModel(downloadedModel);
  }

  Future<_HuggingFaceFile?> _selectModelFile(
    _HuggingFaceModel model,
    List<_HuggingFaceFile> files,
  ) {
    final list = ListView.builder(
      itemCount: files.length,
      itemBuilder: (context, index) {
        final file = files[index];
        final budget = _recommendedModelFileBytes;
        final fitLabel = file.size <= 0 || budget == null
            ? null
            : file.size <= budget
            ? _l10n.localModelsPageModelFitsMemory
            : _l10n.localModelsPageModelExceedsMemory;
        return ListTile(
          title: Text(file.path),
          subtitle: Text(
            [file.sizeLabel, ?fitLabel].join(' · '),
          ),
          onTap: () => Navigator.pop(context, file),
        );
      },
    );
    if (ResponsiveHelper.isDesktop(context)) {
      return showDialog<_HuggingFaceFile>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(model.id),
          content: SizedBox(width: 560, height: 480, child: list),
        ),
      );
    }
    return showModalBottomSheet<_HuggingFaceFile>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.8,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  model.id,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Expanded(child: list),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _loadModel(
    DownloadedLocalModel model, {
    bool registerModel = true,
  }) async {
    if (_loadingModel || _generating || _runtime.isBusy) return;
    final settings = context.read<SettingsProvider>();
    setState(() {
      _loadingModel = true;
      _loadingSource = model.displayName;
      _downloadProgress = null;
      _error = null;
    });
    debugPrint(
      '[LocalChatTrace] settings tester model load start '
      'name=${jsonEncode(model.displayName)} '
      'engine=settings-tester engineReady=${_runtime.engineReady}',
    );
    try {
      await _runtime.loadModel(model);
      debugPrint(
        '[LocalChatTrace] settings tester model load success '
        'name=${jsonEncode(model.displayName)} '
        'engine=settings-tester engineReady=${_runtime.engineReady}',
      );
      if (registerModel) {
        await settings.registerDownloadedLocalModel(model);
      }
      if (!mounted) return;
      setState(() {
        _messages.clear();
        _downloadProgress = 1;
      });
    } catch (error) {
      debugPrint(
        '[LocalChatTrace] settings tester model setup failed '
        'name=${jsonEncode(model.displayName)} '
        'engine=settings-tester error=$error',
      );
      if (mounted) {
        setState(
          () => _error = _l10n.localModelsPageLoadFailed(
            model.displayName,
            '$error',
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _loadingModel = false;
          _loadingSource = null;
        });
      }
    }
  }

  Future<void> _send() async {
    final text = _messageController.text.trim();
    if (_runtime.loadedModel == null ||
        text.isEmpty ||
        _generating ||
        _runtime.isBusy) {
      return;
    }
    var reply = '';
    debugPrint(
      '[LocalChatTrace] settings tester inference request '
      'model=${jsonEncode(_runtime.loadedModel?.displayName)} '
      'engine=settings-tester engineReady=${_runtime.engineReady} '
      'user=${jsonEncode(text)}',
    );
    setState(() {
      _messageController.clear();
      _messages
        ..add((fromUser: true, text: text))
        ..add((fromUser: false, text: ''));
      _generating = true;
    });
    try {
      await for (final text in _runtime.generateTest(text)) {
        if (!mounted) continue;
        reply += text;
        setState(() {
          final last = _messages.last;
          _messages[_messages.length - 1] = (
            fromUser: last.fromUser,
            text: reply,
          );
        });
      }
      debugPrint(
        '[LocalChatTrace] settings tester inference response '
        'model=${jsonEncode(_runtime.loadedModel?.displayName)} '
        'engine=settings-tester '
        'text=${jsonEncode(reply)}',
      );
    } catch (error) {
      debugPrint(
        '[LocalChatTrace] settings tester inference failed '
        'model=${jsonEncode(_runtime.loadedModel?.displayName)} '
        'engine=settings-tester '
        'error=$error',
      );
      if (mounted) {
        setState(() {
          if (reply.isEmpty &&
              _messages.isNotEmpty &&
              !_messages.last.fromUser) {
            _messages.removeLast();
          }
          _error = _l10n.localModelsPageReplyFailed('$error');
        });
      }
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _unloadModel() async {
    try {
      await _runtime.unloadModel();
      if (!mounted) return;
      setState(() {
        _messages.clear();
      });
    } catch (error) {
      if (mounted) {
        setState(() => _error = _l10n.localModelsPageUnloadFailed('$error'));
      }
    }
  }

  @override
  void dispose() {
    _runtime.removeListener(_onRuntimeChanged);
    _downloadClient?.close();
    _searchController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loadedModel = _runtime.loadedModel;
    final sessionReady = loadedModel != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(_l10n.localModelsPageTitle),
        actions: [
          if (_loadingModel)
            IconButton(
              tooltip: _l10n.localModelsPageCancelDownload,
              onPressed: () {
                _runtime.cancelCurrentOperation();
                _downloadClient?.close();
              },
              icon: const Icon(Lucide.X),
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (kIsWeb)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          _l10n.localModelsPageBrowserNotice,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    if (_physicalRamBytes case final ramBytes?)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          _l10n.localModelsPageDeviceFit(
                            _formatGigabytes(ramBytes),
                            _formatGigabytes(_recommendedModelFileBytes!),
                          ),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          _l10n.localModelsPageDeviceMemoryUnavailable,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    if (loadedModel != null)
                      Card(
                        child: ListTile(
                          leading: const Icon(Lucide.Box),
                          title: Text(
                            _l10n.localModelsPageLoadedModel(
                              loadedModel.displayName,
                            ),
                          ),
                          trailing: IconButton(
                            tooltip: _l10n.localModelsPageUnloadModel,
                            onPressed: _unloadModel,
                            icon: const Icon(Lucide.X),
                          ),
                        ),
                      ),
                    if (loadedModel != null) ...[
                      OutlinedButton.icon(
                        onPressed: _runtime.isBusy || _benchmarking
                            ? null
                            : _runBenchmark,
                        icon: _benchmarking
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Lucide.Play),
                        label: Text(_l10n.localModelsPageBenchmarkCurrent),
                      ),
                      if (_benchmarkResult case final result?)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            _l10n.localModelsPageBenchmarkResult(
                              _benchmarkModelName ?? loadedModel.displayName,
                              result.tokensPerSecond.toStringAsFixed(1),
                            ),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                    ],
                    TextField(
                      controller: _searchController,
                      onSubmitted: (_) => _search(),
                      decoration: InputDecoration(
                        labelText: _l10n.localModelsPageSearchHint,
                        suffixIcon: IconButton(
                          onPressed: _searching ? null : _search,
                          icon: _searching
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Lucide.Search),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (!kIsWeb)
                      OutlinedButton.icon(
                        onPressed:
                            _loadingModel || _generating || _runtime.isBusy
                            ? null
                            : _pickLocalModelFile,
                        icon: const Icon(Lucide.File),
                        label: Text(_l10n.localModelsPageChooseFile),
                      ),
                    if (!kIsWeb) const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed:
                          _loadingModel ||
                              _generating ||
                              _runtime.isBusy ||
                              _benchmarking
                          ? null
                          : _downloadAndLoadSmokeTestModel,
                      icon: const Icon(Lucide.Download),
                      label: Text(_l10n.localModelsPageSmokeTest),
                    ),
                    if (_loadingModel) ...[
                      LinearProgressIndicator(value: _downloadProgress),
                      const SizedBox(height: 4),
                      Text(
                        '${_loadingSource ?? _l10n.localModelsPageTitle}'
                        '${_downloadProgress == null ? '' : ' · ${(_downloadProgress! * 100).round()}%'}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    if (_error case final error?)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          error,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (_results.isNotEmpty)
                SizedBox(
                  height: 190,
                  child: ListView.builder(
                    itemCount: _results.length,
                    itemBuilder: (context, index) {
                      final model = _results[index];
                      return ListTile(
                        dense: true,
                        title: Text(model.id),
                        subtitle: Text(
                          _l10n.localModelsPageDownloadsLabel(
                            model.downloadsLabel,
                          ),
                        ),
                        trailing: const Icon(Lucide.ChevronRight),
                        onTap: _searching ? null : () => _showModelFiles(model),
                      );
                    },
                  ),
                ),
              const Divider(height: 1),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final message = _messages[index];
                    return Align(
                      alignment: message.fromUser
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: SelectableText(
                            message.text.isEmpty ? '…' : message.text,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _messageController,
                          enabled:
                              sessionReady &&
                              !_loadingModel &&
                              !_generating &&
                              !_runtime.isBusy,
                          onSubmitted: (_) => _send(),
                          decoration: InputDecoration(
                            hintText: _l10n.localModelsPageMessageHint,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: _generating
                            ? _runtime.cancelCurrentOperation
                            : sessionReady && !_loadingModel
                            ? _send
                            : null,
                        icon: Icon(
                          _generating ? Lucide.CircleStop : Lucide.ArrowUp,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HuggingFaceModel {
  const _HuggingFaceModel({
    required this.id,
    required this.downloads,
    required this.isGguf,
  });

  final String id;
  final int downloads;
  final bool isGguf;
  String get downloadsLabel => _formatCount(downloads);

  factory _HuggingFaceModel.fromJson(Map<String, dynamic> value) {
    final id = value['id'];
    if (id is! String || id.trim().isEmpty) {
      throw const FormatException('Hugging Face model is missing its id.');
    }
    return _HuggingFaceModel(
      id: id,
      downloads: value['downloads'] is num
          ? (value['downloads'] as num).toInt()
          : 0,
      isGguf:
          value['tags'] is List &&
          (value['tags'] as List).whereType<String>().contains('gguf'),
    );
  }
}

class _HuggingFaceFile {
  const _HuggingFaceFile({
    required this.path,
    required this.size,
    required this.sizeUnavailableLabel,
  });

  final String path;
  final int size;
  final String sizeUnavailableLabel;
  bool get isRunnable =>
      path.toLowerCase().endsWith('.gguf') &&
      !path.toLowerCase().contains('mmproj') &&
      !RegExp(r'-\d{5}-of-\d{5}\.gguf$', caseSensitive: false).hasMatch(path);

  String get sizeLabel => size <= 0 ? sizeUnavailableLabel : _formatBytes(size);

  factory _HuggingFaceFile.fromJson(
    Map<String, dynamic> value, {
    required String sizeUnavailableLabel,
  }) {
    final path = value['path'];
    if (path is! String || path.trim().isEmpty) {
      throw const FormatException('Hugging Face file is missing its path.');
    }
    final lfs = value['lfs'];
    final rawSize = lfs is Map<String, dynamic> ? lfs['size'] : value['size'];
    return _HuggingFaceFile(
      path: path,
      size: rawSize is num ? rawSize.toInt() : 0,
      sizeUnavailableLabel: sizeUnavailableLabel,
    );
  }
}

String _formatBytes(int bytes) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var amount = bytes.toDouble();
  var unit = 0;
  while (amount >= 1024 && unit < units.length - 1) {
    amount /= 1024;
    unit++;
  }
  return '${amount.toStringAsFixed(unit == 0 ? 0 : 1)} ${units[unit]}';
}

String _formatCount(int count) {
  if (count < 1000) return '$count';
  if (count < 1000000) return '${(count / 1000).toStringAsFixed(1)}K';
  return '${(count / 1000000).toStringAsFixed(1)}M';
}
