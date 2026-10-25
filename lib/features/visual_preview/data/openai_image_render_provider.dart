import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../domain/visual_render_error.dart';
import '../domain/visual_render_provider.dart';
import '../models/visual_render_request.dart';
import '../models/visual_render_result.dart';
import 'image_backend_secret_provider.dart';
import 'image_generation_settings.dart';

/// Adapter dos modelos GPT Image da OpenAI atrás de [VisualRenderProvider].
///
/// **Este adapter não conhece a chave da OpenAI e não chama `api.openai.com`.**
/// Ele chama o backend seguro `djproai-image` (Supabase Edge Function), que é
/// quem guarda a chave. Essa é a decisão de arquitetura central: uma chave da
/// OpenAI é uma **credencial de cobrança** — se ela viajasse no binário do
/// desktop, qualquer pessoa com acesso ao arquivo a extrairia e gastaria na
/// conta do operador. O mesmo vale para o gate de custo: a flag local é um
/// aviso de UX, o gate autoritativo vive no servidor e não pode ser contornado
/// pelo cliente.
///
/// O adapter só é selecionado quando o provedor está configurado e o custo foi
/// autorizado explicitamente (ver `visual_preview_providers.dart`). Ainda
/// assim, revalida as pré-condições antes de qualquer rede, para que um caminho
/// direto (teste, chamada manual) falhe de forma estruturada em vez de tocar a
/// rede.
class OpenAiImageRenderProvider implements VisualRenderProvider {
  OpenAiImageRenderProvider({
    required this.client,
    required this.endpoint,
    ImageBackendSecretProvider? secretProvider,
    this.model = ImageGenerationSettings.defaultOpenAiModel,
    this.quality = ImageGenerationSettings.defaultOpenAiQuality,
    this.timeout = defaultTimeout,
    DateTime Function()? clock,
  }) : _secretProvider =
           secretProvider ?? const LocalImageBackendSecretProvider(),
       _clock = clock ?? DateTime.now;

  static const String providerId = 'openai.gpt-image';
  static const String providerName = 'OpenAI · GPT Image';

  /// Geração de imagem é mais lenta que uma resposta de texto. O backend
  /// também tem seu próprio limite; este é o teto do lado do app.
  static const Duration defaultTimeout = Duration(seconds: 180);

  /// Limite de caracteres aceito pelo backend (`maxPromptChars`).
  static const int maxPromptChars = 32000;

  final http.Client client;
  final Duration timeout;

  /// Endpoint do backend seguro `djproai-image` (nunca `api.openai.com`).
  final Uri endpoint;

  /// Modelo GPT Image solicitado (ex.: `gpt-image-1`).
  final String model;

  /// Qualidade solicitada (`low` | `medium` | `high`).
  final String quality;

  final ImageBackendSecretProvider _secretProvider;
  final DateTime Function() _clock;

  @override
  String get id => providerId;

  @override
  String get displayName => providerName;

  @override
  Future<VisualRenderResponse> render(VisualRenderRequest request) async {
    final started = _clock();

    final credential = _secretProvider.resolve();
    if (credential == null || !credential.isUsable) {
      return _error(
        const VisualRenderError(
          code: 'missing_backend_credential',
          message: 'O backend de geração de imagem não está autenticado.',
        ),
      );
    }

    try {
      final response = await client
          .post(
            endpoint,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': 'Bearer ${credential.bearer}',
            },
            body: jsonEncode(_buildPayload(request)),
          )
          .timeout(timeout);

      final decoded = _decodeObject(response.body);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return _error(_errorFromBackend(decoded, response.statusCode));
      }
      if (decoded == null) {
        return _error(
          const VisualRenderError(
            code: 'invalid_response',
            message: 'O provedor de imagem retornou uma resposta inválida.',
            retryable: true,
          ),
        );
      }

      final imageBase64 = decoded['imageBase64'];
      if (imageBase64 is! String || imageBase64.trim().isEmpty) {
        return _error(
          const VisualRenderError(
            code: 'invalid_response',
            message: 'O provedor de imagem retornou uma resposta inválida.',
            retryable: true,
          ),
        );
      }

      final Uint8List bytes;
      try {
        bytes = base64Decode(imageBase64);
      } on FormatException {
        return _error(
          const VisualRenderError(
            code: 'invalid_response',
            message: 'O provedor de imagem retornou uma resposta inválida.',
            retryable: true,
          ),
        );
      }
      if (bytes.isEmpty) {
        return _error(
          const VisualRenderError(
            code: 'invalid_response',
            message: 'O provedor de imagem retornou uma imagem vazia.',
            retryable: true,
          ),
        );
      }

      final mimeType = decoded['mimeType'];
      return VisualRenderResponse(
        result: VisualRenderResult(
          imageBytes: bytes,
          mimeType: mimeType is String && mimeType.trim().isNotEmpty
              ? mimeType.trim()
              : 'image/png',
          isMock: false,
          durationMs: _clock().difference(started).inMilliseconds,
        ),
      );
    } on TimeoutException {
      return _error(
        const VisualRenderError(
          code: 'timeout',
          message: 'O provedor de imagem demorou para responder.',
          retryable: true,
        ),
      );
    } on SocketException {
      return _error(
        const VisualRenderError(
          code: 'provider_unavailable',
          message: 'O provedor de imagem está indisponível no momento.',
          retryable: true,
        ),
      );
    } on http.ClientException {
      return _error(
        const VisualRenderError(
          code: 'provider_unavailable',
          message: 'O provedor de imagem está indisponível no momento.',
          retryable: true,
        ),
      );
    } on Object {
      return _error(
        const VisualRenderError(
          code: 'render_failed',
          message:
              'Não foi possível gerar a imagem agora. Tente novamente.',
          retryable: true,
        ),
      );
    }
  }

  /// Corpo enviado ao backend. O prompt é truncado no limite documentado em vez
  /// de ser recusado: truncar é previsível para o usuário, e o backend
  /// revalida o limite de qualquer forma.
  Map<String, Object?> _buildPayload(VisualRenderRequest request) {
    final prompt = request.effectivePrompt.trim();
    final truncated = prompt.length > maxPromptChars
        ? prompt.substring(0, maxPromptChars)
        : prompt;

    return {
      'prompt': truncated,
      'model': model,
      'quality': quality,
      'size': ImageGenerationSettings.sizeFor(request.width, request.height),
    };
  }

  /// Traduz os códigos estruturados do backend `djproai-image`.
  ///
  /// A tradução existe para que a UI receba uma mensagem em PT-BR acionável, e
  /// para que a decisão de retentativa seja do app — não do texto de erro do
  /// fornecedor.
  VisualRenderError _errorFromBackend(Map<String, dynamic>? body, int status) {
    final error = body?['error'];
    final code = error is Map<String, dynamic> ? error['code'] : null;
    final message = error is Map<String, dynamic> ? error['message'] : null;

    switch (code) {
      case 'paid_generation_disabled':
        return const VisualRenderError(
          code: 'paid_generation_disabled',
          message:
              'A geração de imagem está desabilitada no backend. '
              'O custo precisa ser autorizado no servidor.',
        );
      case 'unauthorized':
        return const VisualRenderError(
          code: 'backend_unauthorized',
          message: 'O backend de geração de imagem recusou a credencial.',
        );
      case 'server_missing_credential':
        return const VisualRenderError(
          code: 'backend_not_configured',
          message: 'O backend de geração de imagem não está configurado.',
        );
      case 'invalid_request':
        return VisualRenderError(
          code: 'invalid_request',
          message:
              message is String && message.trim().isNotEmpty
              ? message.trim()
              : 'O pedido de geração de imagem foi recusado.',
        );
      case 'empty_image':
        return const VisualRenderError(
          code: 'invalid_response',
          message: 'O provedor de imagem não retornou imagem.',
          retryable: true,
        );
      case 'provider_error':
      case 'provider_unavailable':
        return VisualRenderError(
          code: code == 'provider_unavailable'
              ? 'provider_unavailable'
              : 'provider_error',
          message: message is String && message.trim().isNotEmpty
              ? message.trim()
              : 'O provedor de imagem retornou um erro.',
          // 429 e 5xx são transitórios; 400/403 do fornecedor não são.
          retryable: status == 429 || status >= 500,
        );
      default:
        return VisualRenderError(
          code: 'backend_error',
          message:
              message is String && message.trim().isNotEmpty
              ? message.trim()
              : 'O backend de geração de imagem retornou um erro.',
          retryable: status == 429 || status >= 500,
          details: ['status:$status'],
        );
    }
  }

  Map<String, dynamic>? _decodeObject(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  VisualRenderResponse _error(VisualRenderError error) =>
      VisualRenderResponse(error: error);
}
