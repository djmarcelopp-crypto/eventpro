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
/// The app still never holds the API key: this adapter calls the OPPER PRO secure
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

  /// FASE 4D — o caminho com tool calling é mais pesado que o texto puro: o
  /// request leva o schema de todas as ferramentas e a resposta pode vir como
  /// `tool_calls`. Os 30s do caminho legado de texto cortavam esse turno em
  /// silêncio (timeout → `provider_unavailable` → nenhuma ferramenta escolhida,
  /// exatamente o sintoma do chatbox). O limite aqui é o do **turno com
  /// ferramentas**; o caminho de texto continua com o seu próprio.
  static const Duration defaultTimeout = Duration(seconds: 90);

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

    // FASE 4D — o endereço é validado ANTES da tentativa: um endpoint malformado
    // é uma causa distinta (configuração) e não deve ser confundido com o
    // provedor fora do ar.
    final uri = Uri.tryParse(endpoint);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return AgentReasonerResponse(
        diagnostics: ['endpoint:invalid', 'toolsSent:${request.tools.length}'],
        error: const AssistantModelError(
          code: 'invalid_endpoint',
          message: 'O endereço do provedor de IA está inválido.',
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
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': 'Bearer ${credential.token}',
            },
            body: jsonEncode(payload),
          )
          .timeout(timeout);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        // FASE 4D — the backend's own error code/message is the only way to tell
        // a missing credential from an unauthorized bearer or a provider
        // rejection. Dropping it made the earlier investigation blind: every
        // distinct cause collapsed into the same opaque "provider_error".
        final backend = _readError(response.body);
        return AgentReasonerResponse(
          diagnostics: [
            'http:${response.statusCode}',
            'backendCode:${backend?.code ?? 'unknown'}',
            'toolsSent:${request.tools.length}',
          ],
          error: AssistantModelError(
            code: backend?.code ?? 'provider_error',
            message: backend?.message ?? 'O provedor de IA retornou um erro.',
            retryable:
                response.statusCode == 429 || response.statusCode >= 500,
            details: [
              'status:${response.statusCode}',
              ...?backend?.details,
            ],
          ),
        );
      }
      return _parse(response.body, toolsRequested: request.tools.isNotEmpty);
    } on TimeoutException {
      // A requisição saiu e não voltou: distinto de DNS/conexão — aqui o host
      // resolveu e a conexão abriu. Preserva-se o limite que foi excedido.
      final details = [
        'transport:timeout',
        'host:${uri.host}',
        'timeout:${timeout.inSeconds}s',
        'toolsSent:${request.tools.length}',
      ];
      return AgentReasonerResponse(
        diagnostics: details,
        error: AssistantModelError(
          code: 'timeout',
          message: 'O provedor de IA demorou para responder.',
          retryable: true,
          details: details,
        ),
      );
    } on SocketException catch (error) {
      return _transportFailure(error, uri, request.tools.length);
    } on http.ClientException catch (error) {
      return _transportFailure(error, uri, request.tools.length);
    } on FormatException {
      return const AgentReasonerResponse(
        error: AssistantModelError(
          code: 'invalid_response',
          message: 'O provedor de IA retornou uma resposta inválida.',
          retryable: true,
        ),
      );
    } catch (error) {
      // Nenhuma falha pode sair daqui sem nome. Era exatamente esse silêncio que
      // transformava "o domínio do projeto não existe mais" em um opaco
      // `provider_unavailable`, indistinguível de rede caída.
      return _transportFailure(error, uri, request.tools.length);
    }
  }

  /// FASE 4D — converte **qualquer** falha de transporte em um resultado
  /// diagnosticável, preservando o erro original (mensagem, `osError`, host).
  ///
  /// Antes disto, `provider_unavailable` era o mesmo código para DNS não
  /// resolvido, conexão recusada, TLS recusado e conexão derrubada — e vinha sem
  /// mensagem, sem host e sem `osError`. Uma causa de uma linha (o domínio do
  /// projeto deixou de existir) exigiu duas rodadas de investigação porque todas
  /// as causas chegavam com a mesma cara.
  AgentReasonerResponse _transportFailure(
    Object error,
    Uri uri,
    int toolsSent,
  ) {
    final cause = _describeTransport(error);
    final diagnostics = [
      'transport:${cause.kind}',
      'host:${uri.host}',
      ...cause.facts,
      'toolsSent:$toolsSent',
    ];
    return AgentReasonerResponse(
      diagnostics: diagnostics,
      error: AssistantModelError(
        code: cause.code,
        message: cause.message,
        retryable: true,
        details: diagnostics,
      ),
    );
  }

  /// Nomeia a causa de transporte. `dns`, `connect`, `tls`, `client`, `socket`
  /// ou `unknown` — nunca "indisponível" para tudo.
  static ({String kind, String code, String message, List<String> facts})
  _describeTransport(Object error) {
    final socket = error is SocketException ? error : null;
    final osError = socket?.osError;
    final message = _redact(_rawMessage(error));
    final osMessage = osError == null ? '' : _redact(osError.message);
    final facts = <String>[
      'type:${error.runtimeType}',
      if (socket?.address != null) 'address:${socket!.address}',
      if (socket?.port != null) 'port:${socket!.port}',
      if (osError != null) 'osError:${osError.errorCode}:$osMessage',
      if (message.isNotEmpty) 'message:$message',
      if (error is http.ClientException &&
          (error.uri?.host.isNotEmpty ?? false))
        'uriHost:${error.uri!.host}',
    ];
    final lowered = '$message $osMessage'.toLowerCase();

    if (error is HandshakeException ||
        lowered.contains('handshake') ||
        lowered.contains('certificate')) {
      return (
        kind: 'tls',
        code: 'provider_tls_failure',
        message: 'A conexão segura com o provedor de IA falhou.',
        facts: facts,
      );
    }
    // "Failed host lookup" (Linux/Android), "nodename nor servname provided"
    // (macOS/iOS) e "Name or service not known" são a mesma coisa: o **nome** não
    // existe. É a assinatura de um projeto removido/pausado no provedor.
    if (lowered.contains('host lookup') ||
        lowered.contains('nodename') ||
        lowered.contains('name or service') ||
        lowered.contains('no address associated')) {
      return (
        kind: 'dns',
        code: 'provider_dns_failure',
        message: 'O endereço do provedor de IA não pôde ser resolvido (DNS).',
        facts: facts,
      );
    }
    if (lowered.contains('refused') ||
        lowered.contains('reset') ||
        lowered.contains('broken pipe') ||
        lowered.contains('unreachable') ||
        lowered.contains('network is down')) {
      return (
        kind: 'connect',
        code: 'provider_connect_failure',
        message: 'Não foi possível conectar ao provedor de IA.',
        facts: facts,
      );
    }
    return (
      kind: error is http.ClientException ? 'client' : 'socket',
      code: 'provider_unavailable',
      message: 'O provedor de IA está indisponível no momento.',
      facts: facts,
    );
  }

  static String _rawMessage(Object error) {
    if (error is SocketException) return error.message;
    if (error is http.ClientException) return error.message;
    return error.toString();
  }

  /// Nunca deixa um token vazar para um log ou para a resposta: remove o header
  /// montado e qualquer sequência longa com cara de credencial. O resto da
  /// mensagem é o que dá valor diagnóstico, então só isso é preservado.
  static String _redact(String value) {
    var out = value.replaceAll(RegExp(r'Bearer\s+\S+'), 'Bearer <removido>');
    out = out.replaceAll(RegExp(r'[A-Za-z0-9_\-\.]{40,}'), '<removido>');
    return out.length > 300 ? '${out.substring(0, 300)}…' : out;
  }

  /// FASE 4D — parses the backend answer and records what happened to the
  /// **tool channel**. The distinction below is the whole point: a model that
  /// answered with text still gets `toolCalls: []` from a correct backend, while
  /// a backend that never implemented tool calling omits the field entirely.
  /// Only the second is a broken channel, and it is exactly what turns the
  /// operational brain into a chatbox without anybody noticing.
  AgentReasonerResponse _parse(
    String body, {
    required bool toolsRequested,
  }) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Resposta não é um objeto JSON.');
    }

    final rawError = decoded['error'];
    if (rawError is Map<String, dynamic>) {
      return AgentReasonerResponse(
        diagnostics: ['errorBodyCode:${rawError['code'] ?? 'unknown'}'],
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

    final channel = switch (rawCalls) {
      null => toolsRequested ? 'toolChannel:ABSENT' : 'toolChannel:not-requested',
      _ => 'toolChannel:present',
    };

    return AgentReasonerResponse(
      content: (decoded['content'] as String?) ?? '',
      toolCalls: calls,
      finishReason: decoded['finishReason'] as String?,
      usage: usage,
      diagnostics: [
        channel,
        'toolCalls:${calls.length}',
        'finish:${decoded['finishReason'] ?? 'unknown'}',
      ],
    );
  }

  /// Reads the backend's structured error (`{error:{code,message,details}}`)
  /// without ever throwing and without echoing anything the server did not send.
  static _BackendError? _readError(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map) return null;
      final raw = decoded['error'];
      if (raw is! Map) return null;
      final details = raw['details'];
      return _BackendError(
        code: (raw['code'] as String?)?.trim(),
        message: (raw['message'] as String?)?.trim(),
        details: details is List
            ? [for (final item in details) item.toString()]
            : const [],
      );
    } catch (_) {
      return null;
    }
  }
}

/// FASE 4D — the pieces of a backend error worth keeping, and nothing else.
class _BackendError {
  const _BackendError({this.code, this.message, this.details = const []});

  final String? code;
  final String? message;
  final List<String> details;
}
