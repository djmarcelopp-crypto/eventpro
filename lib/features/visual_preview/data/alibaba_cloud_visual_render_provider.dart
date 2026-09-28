import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../domain/visual_render_error.dart';
import '../domain/visual_render_provider.dart';
import '../models/visual_render_request.dart';
import '../models/visual_render_result.dart';
import 'alibaba_cloud_secret_provider.dart';
import 'alibaba_cloud_visual_config.dart';

/// Adapter do Alibaba Cloud Model Studio atrás de [VisualRenderProvider].
///
/// Chama o endpoint oficial do Model Studio (região Singapore por padrão)
/// com o modelo `wan2.7-image-pro` e baixa os bytes da imagem resultante.
/// A API key nunca é hardcoded nem versionada — vem de
/// [AlibabaCloudSecretProvider] (build-time) e viaja apenas no header
/// `Authorization` do request.
///
/// Falhas são devolvidas como [VisualRenderResponse] com [VisualRenderError]
/// estruturado — exceções esperadas nunca atravessam o domínio.
class AlibabaCloudVisualRenderProvider implements VisualRenderProvider {
  AlibabaCloudVisualRenderProvider({
    required this.client,
    AlibabaCloudSecretProvider? secretProvider,
    AlibabaCloudVisualConfigResolver? configResolver,
    this.timeout = defaultTimeout,
    DateTime Function()? clock,
  }) : _secretProvider =
           secretProvider ?? const LocalAlibabaCloudSecretProvider(),
       _configResolver =
           configResolver ?? const EnvAlibabaCloudVisualConfigResolver(),
       _clock = clock ?? DateTime.now;

  static const String providerId = 'alibaba.wan27';
  static const String providerName = 'Alibaba Cloud · Wan 2.7 Image Pro';
  static const Duration defaultTimeout = Duration(seconds: 90);

  /// Limite de caracteres do prompt documentado pela API.
  static const int maxPromptChars = 5000;

  final http.Client client;
  final Duration timeout;
  final AlibabaCloudSecretProvider _secretProvider;
  final AlibabaCloudVisualConfigResolver _configResolver;
  final DateTime Function() _clock;

  @override
  String get id => providerId;

  @override
  String get displayName => providerName;

  @override
  Future<VisualRenderResponse> render(VisualRenderRequest request) async {
    final started = _clock();

    final config = _configResolver.resolve();
    if (config == null || !config.isConfigured) {
      return _error(
        const VisualRenderError(
          code: 'missing_config',
          message: 'A configuração do provedor de imagem está incompleta.',
        ),
      );
    }

    final credential = _secretProvider.resolve();
    if (credential == null || !credential.isUsable) {
      return _error(
        const VisualRenderError(
          code: 'missing_api_key',
          message: 'A chave do provedor de imagem não está configurada.',
        ),
      );
    }

    try {
      final payload = _buildPayload(request, config);
      final generation = await client
          .post(
            config.generationEndpoint,
            headers: _headers(credential),
            body: jsonEncode(payload),
          )
          .timeout(timeout);
      // Diagnóstico temporário (FASE 2) — sem expor a chave nem o prompt integral.
      debugPrint(
        'ALIBABA_HTTP status=${generation.statusCode} '
        'curl -X POST ${config.generationEndpoint} '
        '-d content_length=${generation.body.length}',
      );

      if (generation.statusCode < 200 || generation.statusCode >= 300) {
        debugPrint(
          'ALIBABA_HTTP erro_body=${_safeErrorPreview(generation.body)}',
        );
        return _error(
          VisualRenderError(
            code: 'provider_error',
            message:
                _errorMessageFrom(generation.body) ??
                'O provedor de imagem retornou um erro.',
            retryable:
                generation.statusCode == 429 || generation.statusCode >= 500,
            details: ['status:${generation.statusCode}'],
          ),
        );
      }

      final imageUrl = _parseImageUrl(generation.body);
      final imageBytes = await _downloadImage(imageUrl);
      debugPrint(
        'ALIBABA_JSON ok image_bytes=${imageBytes.length} url_base=${_safeUrlHost(imageUrl)}',
      );

      return VisualRenderResponse(
        result: VisualRenderResult(
          imageBytes: imageBytes,
          mimeType: 'image/png',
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
    } on FormatException {
      return _error(
        const VisualRenderError(
          code: 'invalid_response',
          message: 'O provedor de imagem retornou uma resposta inválida.',
          retryable: true,
        ),
      );
    } on _ImageDownloadException {
      return _error(
        const VisualRenderError(
          code: 'image_download_failed',
          message:
              'A imagem foi gerada, mas não foi possível baixá-la agora. '
              'Tente novamente.',
          retryable: true,
        ),
      );
    } on Object {
      return _error(
        const VisualRenderError(
          code: 'render_failed',
          message:
              'Não foi possível gerar a visualização agora. Tente novamente.',
          retryable: true,
        ),
      );
    }
  }

  Map<String, String> _headers(AlibabaCloudCredential credential) {
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer ${credential.apiKey}',
    };
  }

  /// Monta o corpo do request de geração do `wan2.7-image-pro`.
  ///
  /// Usa o formato customizado `width*height` para respeitar a proporção do
  /// pedido original. `watermark: false` evita a marca "AI Generated" no
  /// canto da imagem — o documento permanece limpo para apresentação.
  /// `thinking_mode: true` é o perfil premium: a documentação oficial define
  /// o default como `true` e indica que ativa capacidades de inferência
  /// extras que "improve output quality" (à custa de tempo de geração).
  Map<String, Object?> _buildPayload(
    VisualRenderRequest request,
    AlibabaCloudVisualConfig config,
  ) {
    final prompt = request.brief.prompt.trim();
    final truncated = prompt.length > maxPromptChars
        ? prompt.substring(0, maxPromptChars)
        : prompt;

    return {
      'model': config.modelId,
      'input': {
        'messages': [
          {
            'role': 'user',
            'content': [
              {'text': truncated},
            ],
          },
        ],
      },
      'parameters': {
        'size': '${request.width}*${request.height}',
        'n': 1,
        'watermark': false,
        'thinking_mode': true,
      },
    };
  }

  /// Extrai a URL da imagem de `output.choices[0].message.content[0].image`.
  String _parseImageUrl(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Resposta não é um objeto JSON.');
    }
    final output = decoded['output'];
    if (output is! Map<String, dynamic>) {
      throw const FormatException('Resposta sem bloco output.');
    }
    final choices = output['choices'];
    if (choices is! List || choices.isEmpty) {
      throw const FormatException('Resposta sem choices.');
    }
    final first = choices.first;
    if (first is! Map<String, dynamic>) {
      throw const FormatException('Choice inválido.');
    }
    final message = first['message'];
    if (message is! Map<String, dynamic>) {
      throw const FormatException('Choice sem message.');
    }
    final content = message['content'];
    if (content is! List || content.isEmpty) {
      throw const FormatException('Message sem conteúdo.');
    }
    final firstContent = content.first;
    if (firstContent is! Map<String, dynamic>) {
      throw const FormatException('Conteúdo inválido.');
    }
    final image = firstContent['image'];
    if (image is! String || image.trim().isEmpty) {
      throw const FormatException('Imagem ausente na resposta.');
    }
    return image.trim();
  }

  Future<Uint8List> _downloadImage(String url) async {
    final response = await client.get(Uri.parse(url)).timeout(timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _ImageDownloadException('status:${response.statusCode}');
    }
    return response.bodyBytes;
  }

  /// Tenta extrair a mensagem de erro documentada pelo Model Studio
  /// (`{ "code": ..., "message": ... }`) quando o request falha.
  String? _errorMessageFrom(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final message = decoded['message'];
        if (message is String && message.trim().isNotEmpty) {
          return message.trim();
        }
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  /// Pré-visualização segura do corpo de erro (nunca a chave nem o prompt).
  String _safeErrorPreview(String body) {
    if (body.isEmpty) {
      return '(vazio)';
    }
    if (body.length <= 220) {
      return body;
    }
    return '${body.substring(0, 220)}...';
  }

  /// Apenas o host da URL da imagem (sem query/assinatura) para diagnóstico.
  String _safeUrlHost(String url) {
    try {
      final uri = Uri.parse(url);
      return uri.host;
    } on FormatException {
      return '(url inválida)';
    }
  }

  VisualRenderResponse _error(VisualRenderError error) {
    return VisualRenderResponse(error: error);
  }
}

class _ImageDownloadException implements Exception {
  const _ImageDownloadException([this.details]);

  final String? details;

  @override
  String toString() => 'Image download failed: ${details ?? 'unknown'}';
}
