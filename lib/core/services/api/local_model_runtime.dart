import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show ChangeNotifier, debugPrint;
import 'package:llamadart/llamadart.dart';

import '../../models/downloaded_local_model.dart';
import '../../models/token_usage.dart';
import '../../providers/settings_provider.dart';
import '../../../utils/mcp_structured_image.dart';
import 'chat_api_helpers.dart';
import 'stream/stream_chunk.dart';
import 'stream/stream_chunk_emit.dart';

class LocalModelRuntime extends ChangeNotifier {
  LocalModelRuntime._();

  static final LocalModelRuntime instance = LocalModelRuntime._();

  final LlamaEngine _engine = LlamaEngine(LlamaBackend());
  Future<void> _tail = Future<void>.value();
  String? _loadedModelId;
  DownloadedLocalModel? _loadedModel;
  ChatSession? _testerSession;
  Object? _activeRequest;
  ModelDownloadCancelToken? _loadCancelToken;
  var _pendingOperations = 0;

  bool get engineReady => _engine.isReady;

  bool get isBusy => _pendingOperations > 0;

  DownloadedLocalModel? get loadedModel =>
      _engine.isReady ? _loadedModel : null;

  bool isModelLoaded(String modelId) =>
      _loadedModelId == modelId && _engine.isReady;

  Future<void> loadModel(DownloadedLocalModel model) async {
    final released = await _acquireTurn();
    try {
      final logModelId = model.repositoryId == null ? 'local-file' : model.id;
      debugPrint(
        '[LocalChatTrace] local provider model load requested '
        'name=${jsonEncode(model.displayName)} modelId=$logModelId '
        'engine=normal-chat',
      );
      await _ensureModelLoaded(model, logModelId: logModelId);
    } finally {
      _releaseTurn(released);
    }
  }

  Future<Completer<void>> _acquireTurn() async {
    final previous = _tail;
    final released = Completer<void>();
    _tail = released.future;
    _pendingOperations++;
    notifyListeners();
    await previous;
    return released;
  }

  void _releaseTurn(Completer<void> released) {
    _pendingOperations--;
    notifyListeners();
    released.complete();
  }

  void cancelCurrentOperation() {
    _loadCancelToken?.cancel();
    _engine.cancelGeneration();
  }

  Future<void> unloadModel() async {
    cancelCurrentOperation();
    final released = await _acquireTurn();
    try {
      await _engine.unloadModel();
      _loadedModelId = null;
      _loadedModel = null;
      _testerSession = null;
      notifyListeners();
    } finally {
      _releaseTurn(released);
    }
  }

  Stream<String> generateTest(String prompt) async* {
    final released = await _acquireTurn();
    final request = Object();
    _activeRequest = request;
    try {
      if (!_engine.isReady) {
        throw StateError('No local model is loaded.');
      }
      final session = _testerSession ??= ChatSession(_engine);
      await for (final chunk in session.create([
        LlamaTextContent(prompt),
      ], params: const GenerationParams(maxTokens: 256))) {
        if (!identical(_activeRequest, request)) {
          throw StateError('Local model generation was cancelled.');
        }
        if (chunk.text.isNotEmpty) yield chunk.text;
      }
    } finally {
      if (identical(_activeRequest, request)) _activeRequest = null;
      _releaseTurn(released);
    }
  }

  Future<({int tokens, double tokensPerSecond})> benchmarkCurrentModel() async {
    final released = await _acquireTurn();
    final request = Object();
    _activeRequest = request;
    try {
      if (!_engine.isReady || _loadedModel == null) {
        throw StateError('No local model is loaded.');
      }
      final session = ChatSession(_engine);
      final output = StringBuffer();
      var generatedTokens = 0;
      final stopwatch = Stopwatch()..start();
      await for (final chunk in session.create(const [
        LlamaTextContent('Count upward from one. Continue until stopped.'),
      ], params: const GenerationParams(maxTokens: 32, temp: 0.1, topP: 0.9))) {
        if (!identical(_activeRequest, request)) {
          throw StateError('Local model benchmark was cancelled.');
        }
        if (chunk.usage case final usage? when usage.completionTokens > 0) {
          generatedTokens = usage.completionTokens;
        }
        output.write(chunk.text);
      }
      stopwatch.stop();
      if (generatedTokens == 0) {
        generatedTokens = (output.length / 4).ceil();
      }
      if (generatedTokens == 0 || stopwatch.elapsedMicroseconds == 0) {
        throw StateError(
          'Local model benchmark returned no measurable output.',
        );
      }
      return (
        tokens: generatedTokens,
        tokensPerSecond:
            generatedTokens *
            Duration.microsecondsPerSecond /
            stopwatch.elapsedMicroseconds,
      );
    } finally {
      if (identical(_activeRequest, request)) _activeRequest = null;
      _releaseTurn(released);
    }
  }

  Stream<StreamChunk> generate({
    required ProviderConfig config,
    required String modelId,
    required List<Map<String, dynamic>> messages,
    List<Map<String, dynamic>>? tools,
    ToolCallHandler? onToolCall,
    double? temperature,
    double? topP,
    int? maxTokens,
    required bool Function() isCancelled,
    required Future<void> cancelled,
    void Function()? onRequestDispatched,
  }) async* {
    final model = _modelFromConfig(config, modelId);
    final logModelId = model.repositoryId == null ? 'local-file' : modelId;
    final userMessages = messages
        .where((message) => message['role'] == 'user')
        .map((message) => _textContent(message['content']))
        .where((text) => text.isNotEmpty)
        .toList(growable: false);
    debugPrint(
      '[LocalChatTrace] normal-chat inference request '
      'provider=${config.name} model=${jsonEncode(model.displayName)} '
      'modelId=$logModelId messages=${messages.length} '
      'user=${jsonEncode(userMessages)}',
    );
    final toolDefinitions = _toolDefinitions(tools);
    if (toolDefinitions.isNotEmpty && onToolCall == null) {
      throw StateError('Local model tool calls need an application handler.');
    }

    final request = Object();
    final released = await _acquireTurn();
    _activeRequest = request;
    _testerSession = null;
    unawaited(
      cancelled.then((_) {
        if (!identical(_activeRequest, request)) return;
        _loadCancelToken?.cancel();
        _engine.cancelGeneration();
      }),
    );
    String? finishReason;
    String? responseId;
    try {
      if (isCancelled()) {
        throw StateError('Local model generation was cancelled.');
      }
      final session = ChatSession(_engine);
      final systemPrompts = <String>[];
      for (final message in _messages(messages)) {
        if (message.role == LlamaChatRole.system) {
          if (message.content.isNotEmpty) systemPrompts.add(message.content);
        } else {
          session.addMessage(message);
        }
      }
      session.systemPrompt = systemPrompts.isEmpty
          ? null
          : systemPrompts.join('\n\n');
      onRequestDispatched?.call();
      await _ensureModelLoaded(model, logModelId: logModelId);
      debugPrint(
        '[LocalChatTrace] normal-chat inference started '
        'name=${jsonEncode(model.displayName)} modelId=$logModelId '
        'engine=normal-chat engineReady=${_engine.isReady}',
      );

      var toolRounds = 0;
      var receivedVisibleText = false;
      final fullResponse = StringBuffer();
      while (true) {
        if (isCancelled()) {
          throw StateError('Local model generation was cancelled.');
        }
        var textStarted = false;
        var reasoningStarted = false;
        final responseText = StringBuffer();
        final textId = 'local-text-${DateTime.now().microsecondsSinceEpoch}';
        final reasoningId = '$textId-reasoning';
        final toolCalls = <LlamaCompletionChunkToolCall>[];
        String? roundFinishReason;
        var promptTokens = 0;
        var completionTokens = 0;
        await for (final chunk in session.create(
          const [],
          params: GenerationParams(
            maxTokens: maxTokens ?? 512,
            temp: temperature ?? 0.8,
            topP: topP ?? 0.9,
          ),
          tools: toolDefinitions.isEmpty ? null : toolDefinitions,
          toolChoice: toolDefinitions.isEmpty ? null : ToolChoice.auto,
        )) {
          if (isCancelled()) {
            throw StateError('Local model generation was cancelled.');
          }
          responseId = chunk.id;
          final usage = chunk.usage;
          if (usage != null) {
            promptTokens = usage.promptTokens;
            completionTokens = usage.completionTokens;
          }
          final choice = chunk.choices.isEmpty ? null : chunk.choices.first;
          if (choice == null) continue;
          roundFinishReason = choice.finishReason ?? roundFinishReason;
          final delta = choice.delta;
          final thinking = delta.thinking;
          if (thinking != null && thinking.isNotEmpty) {
            if (!reasoningStarted) {
              reasoningStarted = true;
              yield ReasoningStart(id: reasoningId);
            }
            yield ReasoningDelta(id: reasoningId, text: thinking);
          }
          final text = delta.content;
          if (text != null && text.isNotEmpty) {
            receivedVisibleText = true;
            responseText.write(text);
            fullResponse.write(text);
            if (!textStarted) {
              textStarted = true;
              yield TextStart(textId);
            }
            yield TextDelta(id: textId, text: text);
          }
          if (delta.toolCalls case final calls?) {
            toolCalls.addAll(calls);
          }
        }
        if (!session.lastRequestFitContext &&
            (toolCalls.isNotEmpty || responseText.isEmpty)) {
          throw StateError(
            'Local model prompt exceeds the available context window.',
          );
        }
        finishReason = roundFinishReason ?? finishReason;
        if (textStarted) yield TextEnd(textId);
        if (reasoningStarted) yield ReasoningEnd(id: reasoningId);
        if (promptTokens > 0 || completionTokens > 0) {
          yield Usage(
            TokenUsage(
              promptTokens: promptTokens,
              completionTokens: completionTokens,
            ),
            startsRequest: true,
          );
        }
        if (toolCalls.isEmpty) break;
        if (toolRounds >= 5) {
          throw StateError('Local model exceeded five tool-call rounds.');
        }
        toolRounds++;
        yield* emitToolCalls([
          for (final call in toolCalls)
            emitToolCall(
              id: call.id!,
              name: call.function!.name!,
              arguments: _toolCallContent(call).arguments,
            ),
        ]);
        yield const AssistantRoundEnd();
        for (final call in toolCalls) {
          final function = call.function!;
          final name = function.name!;
          final rawArguments = function.arguments ?? '{}';
          final arguments = jsonDecode(rawArguments) as Map<String, dynamic>;
          final id = call.id!;
          final result = await onToolCall!(name, arguments, toolCallId: id);
          final parsed = ClientToolResult.fromHandler(result);
          yield* emitToolResults([
            emitToolResult(
              id: id,
              name: name,
              arguments: arguments,
              content: parsed.content,
              metadata: parsed.metadata,
            ),
          ]);
          session.addMessage(
            LlamaChatMessage.withContent(
              role: LlamaChatRole.tool,
              content: [
                LlamaToolResultContent(
                  id: id,
                  name: name,
                  result: parsed.content,
                ),
              ],
            ),
          );
        }
      }
      debugPrint(
        '[LocalChatTrace] normal-chat inference response '
        'name=${jsonEncode(model.displayName)} modelId=$logModelId '
        'visibleText=$receivedVisibleText '
        'text=${jsonEncode(fullResponse.toString())}',
      );
      if (!receivedVisibleText) {
        debugPrint(
          '[LocalChatTrace] normal-chat model completed without visible text '
          'name=${jsonEncode(model.displayName)} modelId=$logModelId '
          'finishReason=$finishReason',
        );
        throw StateError(
          'Local model completed without returning a visible text response.',
        );
      }
      yield Finish(
        finishReason: finishReason ?? 'stop',
        responseId: responseId,
        model: modelId,
      );
    } finally {
      _activeRequest = null;
      _loadCancelToken = null;
      _releaseTurn(released);
    }
  }

  Future<void> _ensureModelLoaded(
    DownloadedLocalModel model, {
    required String logModelId,
  }) async {
    final alreadyLoaded = _loadedModelId == model.id && _engine.isReady;
    debugPrint(
      '[LocalChatTrace] normal-chat model selected '
      'name=${jsonEncode(model.displayName)} modelId=$logModelId '
      'loaded=$alreadyLoaded engineReady=${_engine.isReady}',
    );
    if (alreadyLoaded) {
      _loadedModel = model;
      debugPrint(
        '[LocalChatTrace] normal-chat model already loaded '
        'name=${jsonEncode(model.displayName)} modelId=$logModelId '
        'engine=normal-chat engineReady=${_engine.isReady}',
      );
      return;
    }

    debugPrint(
      '[LocalChatTrace] normal-chat model load start '
      'name=${jsonEncode(model.displayName)} modelId=$logModelId '
      'previousModelLoaded=${_loadedModelId != null} '
      'engine=normal-chat engineReady=${_engine.isReady}',
    );
    final loadToken = ModelDownloadCancelToken();
    _loadCancelToken = loadToken;
    try {
      if (_engine.isReady) {
        await _engine.unloadModel();
        _loadedModelId = null;
        _loadedModel = null;
        _testerSession = null;
        notifyListeners();
      }
      await _engine.setModel(
        LlamaModel(model.source),
        params: _modelParams(model),
        download: ModelLoadOptions(cancelToken: loadToken),
      );
      if (!_engine.isReady) {
        throw StateError('The normal-chat engine did not become ready.');
      }
    } catch (error) {
      debugPrint(
        '[LocalChatTrace] normal-chat model load failed '
        'name=${jsonEncode(model.displayName)} modelId=$logModelId '
        'error=$error',
      );
      rethrow;
    } finally {
      if (identical(_loadCancelToken, loadToken)) {
        _loadCancelToken = null;
      }
    }
    _loadedModelId = model.id;
    _loadedModel = model;
    _testerSession = null;
    notifyListeners();
    debugPrint(
      '[LocalChatTrace] normal-chat model load success '
      'name=${jsonEncode(model.displayName)} modelId=$logModelId '
      'loaded=${_loadedModelId == model.id} '
      'engine=normal-chat engineReady=${_engine.isReady}',
    );
  }

  static const _ggufModelParams = ModelParams(
    contextSize: 2048,
    flashAttention: FlashAttention.enabled,
    cacheTypeK: KvCacheType.q8_0,
    cacheTypeV: KvCacheType.q8_0,
  );

  static const _otherModelParams = ModelParams(contextSize: 2048);

  static ModelParams _modelParams(DownloadedLocalModel model) {
    final path = model.localPath ?? model.filePath ?? '';
    return path.toLowerCase().endsWith('.litertlm')
        ? _otherModelParams
        : _ggufModelParams;
  }

  static DownloadedLocalModel _modelFromConfig(
    ProviderConfig config,
    String modelId,
  ) {
    final raw = config.modelOverrides[modelId];
    if (raw is! Map || raw['localModel'] is! Map) {
      throw StateError('Downloaded local model metadata is missing.');
    }
    final model = DownloadedLocalModel.fromJson(
      Map<String, dynamic>.from(raw['localModel'] as Map),
    );
    if (model.id != modelId) {
      throw StateError('Downloaded local model ID does not match the route.');
    }
    return model;
  }

  static List<LlamaChatMessage> _messages(List<Map<String, dynamic>> messages) {
    var end = messages.length;
    if (end > 0) {
      final last = messages.last;
      final toolCalls = last['tool_calls'];
      if (last['role'] == 'assistant' &&
          _textContent(last['content']).isEmpty &&
          (toolCalls is! List || toolCalls.isEmpty)) {
        end--;
      }
    }
    return [for (final message in messages.take(end)) _message(message)];
  }

  static LlamaChatMessage _message(Map<String, dynamic> message) {
    final rawRole = message['role'];
    final role = switch (rawRole) {
      'system' || 'developer' => LlamaChatRole.system,
      'assistant' => LlamaChatRole.assistant,
      'tool' => LlamaChatRole.tool,
      _ => LlamaChatRole.user,
    };
    final content = message['content'];
    final text = _textContent(content);
    final parts = <LlamaContentPart>[
      if (text.isNotEmpty) LlamaTextContent(text),
    ];
    if (role == LlamaChatRole.assistant && message['tool_calls'] is List) {
      for (final rawCall in message['tool_calls'] as List) {
        if (rawCall is! Map) continue;
        final function = rawCall['function'];
        if (function is! Map) continue;
        final rawArguments = function['arguments']?.toString() ?? '{}';
        parts.add(
          _toolCallContent(
            LlamaCompletionChunkToolCall(
              index: parts.length,
              id: rawCall['id']?.toString(),
              function: LlamaCompletionChunkFunction(
                name: function['name']?.toString(),
                arguments: rawArguments,
              ),
            ),
          ),
        );
      }
    }
    if (role == LlamaChatRole.tool) {
      return LlamaChatMessage.withContent(
        role: role,
        content: [
          LlamaToolResultContent(
            id: message['tool_call_id']?.toString(),
            name: message['name']?.toString() ?? '',
            result: text,
          ),
        ],
      );
    }
    return LlamaChatMessage.withContent(role: role, content: parts);
  }

  static String _textContent(Object? content) {
    if (content == null) return '';
    if (content is String) return content;
    if (content is! List) {
      throw const FormatException('Unsupported local model message content.');
    }
    final texts = <String>[];
    for (final part in content) {
      if (part is Map && part['type'] == 'text' && part['text'] is String) {
        texts.add(part['text'] as String);
      } else {
        throw const FormatException(
          'Local models currently accept text-only message content.',
        );
      }
    }
    return texts.join();
  }

  static LlamaToolCallContent _toolCallContent(
    LlamaCompletionChunkToolCall call,
  ) {
    final function = call.function;
    if (function?.name == null) {
      throw const FormatException(
        'Local model returned a tool call without a name.',
      );
    }
    final rawArguments = function!.arguments ?? '{}';
    final decoded = jsonDecode(rawArguments);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException(
        'Local model tool arguments must be a JSON object.',
      );
    }
    return LlamaToolCallContent(
      id: call.id,
      name: function.name!,
      arguments: decoded,
      rawJson: rawArguments,
    );
  }

  static List<ToolDefinition> _toolDefinitions(
    List<Map<String, dynamic>>? tools,
  ) => [
    for (final tool in tools ?? const <Map<String, dynamic>>[])
      _toolDefinition(tool),
  ];

  static ToolDefinition _toolDefinition(Map<String, dynamic> tool) {
    final function = tool['function'];
    if (function is! Map) {
      throw const FormatException('Invalid local model tool definition.');
    }
    final schema = function['parameters'];
    if (schema is! Map) {
      throw const FormatException(
        'Local model tools need a JSON Schema object.',
      );
    }
    return ToolDefinition.fromJsonSchema(
      name: function['name']?.toString() ?? '',
      description: function['description']?.toString() ?? '',
      schema: Map<String, dynamic>.from(schema),
    );
  }
}
