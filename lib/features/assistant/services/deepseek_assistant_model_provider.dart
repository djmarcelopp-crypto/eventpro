import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../domain/model_provider/assistant_model.dart';
import '../domain/model_provider/assistant_model_credential.dart';
import '../domain/model_provider/assistant_model_message.dart';
import '../domain/model_provider/assistant_model_provider.dart';
import '../domain/model_provider/assistant_model_provider_port.dart';
import '../domain/model_provider/assistant_model_role.dart';
import '../domain/model_provider/assistant_provider_registry.dart';
import 'local_assistant_secret_provider.dart';

/// C5.1 — DeepSeek adapter behind [AssistantModelProviderPort].
///
/// The app depends only on the port (AI-025 / AIModelProvider contract). This
/// provider calls the **OPPER PRO secure backend** (Edge Function), which owns
/// the DeepSeek API key server-side. It never embeds, stores or transmits a
/// secret literal, and it never sends ERP data beyond the request messages.
///
/// Tool Calling (C5.4) is not implemented yet: `supportsTools()` is `false`;
/// the request contract already prepares the tool role and capabilities.
class DeepSeekAssistantModelProvider implements AssistantModelProviderPort {
  DeepSeekAssistantModelProvider({
    required this.client,
    AssistantSecretProvider? secretProvider,
    this.endpointUrl,
    this.timeout = defaultTimeout,
    DateTime Function()? clock,
    AssistantModelProviderObserver? observer,
  }) : _secretProvider = secretProvider ?? const LocalAssistantSecretProvider(),
       _clock = clock ?? DateTime.now,
       _observer = observer ?? const NoopAssistantModelProviderObserver();

  static const String providerId = 'deepseek';
  static const String providerName = 'DeepSeek';
  static const String defaultModelId = 'deepseek-chat';
  static const Duration defaultTimeout = Duration(seconds: 30);

  final http.Client client;

  /// Secure backend endpoint (Flutter → OPPER PRO backend → DeepSeek).
  /// Null/empty means the backend is not configured yet — structured error.
  final String? endpointUrl;
  final Duration timeout;
  final AssistantSecretProvider _secretProvider;
  final DateTime Function() _clock;
  final AssistantModelProviderObserver _observer;
  int _seq = 0;

  /// Descriptor for registry registration.
  static AssistantModelProvider descriptor({int priority = 0}) {
    return AssistantModelProvider(
      id: providerId,
      name: providerName,
      priority: priority,
      capabilities: const AssistantModelCapabilities(
        capabilities: {
          AssistantModelCapability.text,
          AssistantModelCapability.json,
          AssistantModelCapability.streaming,
        },
      ),
      defaultModelId: defaultModelId,
      models: const [
        AssistantModel(
          id: defaultModelId,
          name: 'DeepSeek Chat',
          capabilities: AssistantModelCapabilities(
            capabilities: {
              AssistantModelCapability.text,
              AssistantModelCapability.json,
              AssistantModelCapability.streaming,
            },
          ),
          contextWindowTokens: 65536,
        ),
      ],
      metadata: const AssistantModelMetadata(
        origin: 'c5.1-deepseek',
        notes: 'Secure backend adapter — no embedded key',
      ),
    );
  }

  /// Ready-to-register binding.
  static AssistantProviderRegistration registration({
    DeepSeekAssistantModelProvider? port,
    int priority = 0,
  }) {
    final resolved =
        port ?? DeepSeekAssistantModelProvider(client: http.Client());
    return AssistantProviderRegistration(
      provider: descriptor(priority: priority),
      port: resolved,
    );
  }

  @override
  Future<AssistantModelResponse> complete(AssistantModelRequest request) async {
    final started = _clock().toUtc();
    final endpoint = endpointUrl?.trim();
    if (endpoint == null || endpoint.isEmpty) {
      return _fail(
        started,
        request,
        const AssistantModelError(
          code: 'missing_endpoint',
          message: 'O endpoint seguro do provedor de IA não está configurado.',
        ),
      );
    }

    final credential = await _secretProvider.resolve();
    if (credential == null || !credential.isUsable) {
      return _fail(
        started,
        request,
        const AssistantModelError(
          code: 'missing_credential',
          message: 'A credencial do provedor de IA não está configurada.',
        ),
      );
    }

    try {
      final payload = _buildPayload(request);
      final httpResponse = await client
          .post(
            Uri.parse(endpoint),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': 'Bearer ${credential.token}',
            },
            body: jsonEncode(payload),
          )
          .timeout(timeout);
      final ended = _clock().toUtc();

      if (httpResponse.statusCode < 200 || httpResponse.statusCode >= 300) {
        return _fail(
          started,
          request,
          AssistantModelError(
            code: 'provider_error',
            message: 'O provedor de IA retornou um erro.',
            retryable:
                httpResponse.statusCode == 429 ||
                httpResponse.statusCode >= 500,
            details: ['status:${httpResponse.statusCode}'],
          ),
          ended: ended,
        );
      }

      final parsed = _parseResponse(httpResponse.body, request);
      _observer.record(
        AssistantModelProviderObservation(
          operation: 'complete',
          providerId: providerId,
          modelId: parsed.modelId,
          timestamp: ended,
          latencyMs: ended.difference(started).inMilliseconds,
          usage: parsed.usage,
          capabilities: descriptor().capabilities.capabilities,
          estimatedCostUsd: null,
          success: true,
        ),
      );
      return parsed;
    } on TimeoutException {
      return _fail(
        started,
        request,
        const AssistantModelError(
          code: 'timeout',
          message: 'O provedor de IA demorou para responder.',
          retryable: true,
        ),
      );
    } on SocketException {
      return _fail(
        started,
        request,
        const AssistantModelError(
          code: 'provider_unavailable',
          message: 'O provedor de IA está indisponível no momento.',
          retryable: true,
        ),
      );
    } on http.ClientException {
      return _fail(
        started,
        request,
        const AssistantModelError(
          code: 'provider_unavailable',
          message: 'O provedor de IA está indisponível no momento.',
          retryable: true,
        ),
      );
    } on FormatException {
      return _fail(
        started,
        request,
        const AssistantModelError(
          code: 'invalid_response',
          message: 'O provedor de IA retornou uma resposta inválida.',
          retryable: true,
        ),
      );
    }
  }

  @override
  Stream<AssistantModelResponse> stream(AssistantModelRequest request) async* {
    final full = await complete(request);
    yield full;
  }

  @override
  Future<int> countTokens(AssistantModelRequest request) async {
    var chars = 0;
    for (final message in request.messages) {
      chars += message.content.length;
    }
    return (chars / 4).ceil().clamp(1, 100000);
  }

  @override
  bool supportsVision() => false;

  @override
  bool supportsAudio() => false;

  @override
  bool supportsTools() => false;

  @override
  bool supportsJson() => true;

  @override
  Future<AssistantModelProviderHealth> health() async {
    final endpoint = endpointUrl?.trim();
    final credential = await _secretProvider.resolve();
    final status =
        (endpoint == null || endpoint.isEmpty) ||
            credential == null ||
            !credential.isUsable
        ? AssistantModelProviderHealthStatus.degraded
        : AssistantModelProviderHealthStatus.healthy;
    return AssistantModelProviderHealth(
      status: status,
      checkedAt: _clock().toUtc(),
      message: status == AssistantModelProviderHealthStatus.healthy
          ? 'deepseek endpoint configured'
          : 'deepseek not configured yet',
    );
  }

  // ------------------------------------------------------------------ utils

  Map<String, Object?> _buildPayload(AssistantModelRequest request) {
    return {
      'messages': [
        for (final message in request.messages)
          {'role': message.role.name, 'content': message.content},
      ],
      if (request.modelId != null) 'model': request.modelId,
      if (request.temperature != null) 'temperature': request.temperature,
      if (request.maxTokens != null) 'maxTokens': request.maxTokens,
      'jsonMode': request.jsonMode,
      'stream': false,
    };
  }

  /// Parses the normalized secure-backend response. The OPPER PRO backend owns
  /// the DeepSeek-specific shape, so this domain never depends on vendor names.
  AssistantModelResponse _parseResponse(
    String body,
    AssistantModelRequest request,
  ) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Resposta não é um objeto JSON.');
    }

    final rawError = decoded['error'];
    if (rawError is Map<String, dynamic>) {
      return AssistantModelResponse(
        id: 'deepseek-${_nextId()}',
        providerId: providerId,
        modelId: (decoded['model'] as String?) ?? defaultModelId,
        content: '',
        createdAt: _clock().toUtc(),
        error: AssistantModelError(
          code: (rawError['code'] as String?) ?? 'provider_error',
          message:
              (rawError['message'] as String?) ??
              'O provedor de IA retornou um erro.',
          details: rawError['details'] is List
              ? rawError['details']!.cast<String>()
              : const [],
        ),
        metadata: request.metadata,
      );
    }

    final content = (decoded['content'] as String?) ?? '';
    if (content.trim().isEmpty) {
      throw const FormatException('Resposta sem conteúdo.');
    }
    final rawUsage = decoded['usage'];
    return AssistantModelResponse(
      id: (decoded['id'] as String?) ?? 'deepseek-${_nextId()}',
      providerId: providerId,
      modelId: (decoded['model'] as String?) ?? defaultModelId,
      content: content,
      createdAt: _clock().toUtc(),
      usage: AssistantModelUsage(
        promptTokens: (rawUsage?['promptTokens'] as num?)?.toInt() ?? 0,
        completionTokens: (rawUsage?['completionTokens'] as num?)?.toInt() ?? 0,
        totalTokens: (rawUsage?['totalTokens'] as num?)?.toInt() ?? 0,
      ),
      finishReason: decoded['finishReason'] as String?,
      metadata: request.metadata,
    );
  }

  AssistantModelResponse _fail(
    DateTime started,
    AssistantModelRequest request,
    AssistantModelError error, {
    DateTime? ended,
  }) {
    final finished = ended ?? _clock().toUtc();
    _observer.record(
      AssistantModelProviderObservation(
        operation: 'complete',
        providerId: providerId,
        modelId: request.modelId ?? defaultModelId,
        timestamp: finished,
        latencyMs: finished.difference(started).inMilliseconds,
        capabilities: descriptor().capabilities.capabilities,
        success: false,
        details: [error.code],
      ),
    );
    return AssistantModelResponse(
      id: 'deepseek-${_nextId()}',
      providerId: providerId,
      modelId: request.modelId ?? defaultModelId,
      content: '',
      createdAt: finished,
      error: error,
      metadata: request.metadata,
    );
  }

  String _nextId() => '${++_seq}-${_clock().toUtc().millisecondsSinceEpoch}';
}
