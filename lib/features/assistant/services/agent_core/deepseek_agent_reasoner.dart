import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../domain/agent_core/agent_core.dart';
import '../../domain/model_provider/assistant_model.dart';
import '../../domain/model_provider/assistant_model_credential.dart';
import '../../domain/model_provider/assistant_model_message.dart';
import '../local_assistant_secret_provider.dart';

/// FASE 1 — DeepSeek reasoner with **native tool calling**.
///
/// The app still never holds the API key: this adapter calls the OPPERAI secure
/// backend (`djproai-model`), which now forwards `tools` / `tool_choice` and
/// returns `tool_calls`. The change is additive — a request without tools keeps
/// behaving exactly as before, so the existing text path is preserved.
class DeepSeekAgentReasoner implements AgentReasoner {
  DeepSeekAgentReasoner({
    required this.client,
    AssistantSecretProvider? secretProvider,
    this.endpointUrl,
    this.timeout = defaultTimeout,
    this.modelId = defaultModelId,
  }) : _secretProvider = secretProvider ?? const LocalAssistantSecretProvider();

  static const String providerId = 'deepseek';
  static const String defaultModelId = 'deepseek-chat';
  static const Duration defaultTimeout = Duration(seconds: 30);

  final http.Client client;
  final String? endpointUrl;
  final Duration timeout;
  final String modelId;
  final AssistantSecretProvider _secretProvider;

  /// The adapter really supports tools; kept as an explicit capability so the
  /// composition root can decide between this reasoner and the deterministic
  /// fallback without a provider round-trip.
  bool supportsTools() => true;

  @override
  Future<AgentReasonerResponse> complete(AgentReasonerRequest request) async {
    final endpoint = endpointUrl?.trim();
    if (endpoint == null || endpoint.isEmpty) {
      return const AgentReasonerResponse(
        error: AssistantModelError(
          code: 'missing_endpoint',
          message: 'O endpoint seguro do provedor de IA não está configurado.',
        ),
      );
    }
    final credential = await _secretProvider.resolve();
    if (credential == null || !credential.isUsable) {
      return const AgentReasonerResponse(
        error: AssistantModelError(
          code: 'missing_credential',
          message: 'A credencial do provedor de IA não está configurada.',
        ),
      );
    }

    try {
      final payload = <String, Object?>{
        'model': modelId,
        'stream': false,
        'messages': [
          for (final message in request.messages) message.toOpenAiMap(),
        ],
        if (request.tools.isNotEmpty)
          'tools': [for (final tool in request.tools) tool.toFunctionSchema()],
        if (request.tools.isNotEmpty) 'toolChoice': 'auto',
        if (request.temperature != null) 'temperature': request.temperature,
      };

      final response = await client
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

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return AgentReasonerResponse(
          error: AssistantModelError(
            code: 'provider_error',
            message: 'O provedor de IA retornou um erro.',
            retryable:
                response.statusCode == 429 || response.statusCode >= 500,
            details: ['status:${response.statusCode}'],
          ),
        );
      }
      return _parse(response.body);
    } on TimeoutException {
      return const AgentReasonerResponse(
        error: AssistantModelError(
          code: 'timeout',
          message: 'O provedor de IA demorou para responder.',
          retryable: true,
        ),
      );
    } on SocketException {
      return const AgentReasonerResponse(
        error: AssistantModelError(
          code: 'provider_unavailable',
          message: 'O provedor de IA está indisponível no momento.',
          retryable: true,
        ),
      );
    } on http.ClientException {
      return const AgentReasonerResponse(
        error: AssistantModelError(
          code: 'provider_unavailable',
          message: 'O provedor de IA está indisponível no momento.',
          retryable: true,
        ),
      );
    } on FormatException {
      return const AgentReasonerResponse(
        error: AssistantModelError(
          code: 'invalid_response',
          message: 'O provedor de IA retornou uma resposta inválida.',
          retryable: true,
        ),
      );
    }
  }

  AgentReasonerResponse _parse(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Resposta não é um objeto JSON.');
    }

    final rawError = decoded['error'];
    if (rawError is Map<String, dynamic>) {
      return AgentReasonerResponse(
        error: AssistantModelError(
          code: (rawError['code'] as String?) ?? 'provider_error',
          message:
              (rawError['message'] as String?) ??
              'O provedor de IA retornou um erro.',
          details: rawError['details'] is List
              ? rawError['details']!.cast<String>()
              : const [],
        ),
      );
    }

    final rawUsage = decoded['usage'];
    final usage = AssistantModelUsage(
      promptTokens: (rawUsage?['promptTokens'] as num?)?.toInt() ?? 0,
      completionTokens: (rawUsage?['completionTokens'] as num?)?.toInt() ?? 0,
      totalTokens: (rawUsage?['totalTokens'] as num?)?.toInt() ?? 0,
    );

    final rawCalls = decoded['toolCalls'];
    final calls = <AgentToolCall>[];
    if (rawCalls is List) {
      for (final raw in rawCalls) {
        final call = AgentToolCall.fromJson(raw);
        if (call != null) calls.add(call);
      }
    }

    return AgentReasonerResponse(
      content: (decoded['content'] as String?) ?? '',
      toolCalls: calls,
      finishReason: decoded['finishReason'] as String?,
      usage: usage,
    );
  }
}
