import 'package:eventpro/features/visual_preview/data/alibaba_cloud_placeholder_guard.dart';
import 'package:eventpro/features/visual_preview/data/alibaba_cloud_secret_provider.dart';
import 'package:eventpro/features/visual_preview/data/alibaba_cloud_visual_config.dart';
import 'package:eventpro/features/visual_preview/data/alibaba_cloud_visual_render_provider.dart';
import 'package:eventpro/features/visual_preview/data/mock_visual_render_provider.dart';
import 'package:eventpro/features/visual_preview/models/visual_brief.dart';
import 'package:eventpro/features/visual_preview/models/visual_direction.dart';
import 'package:eventpro/features/visual_preview/models/visual_render_request.dart';
import 'package:eventpro/features/visual_preview/providers/visual_preview_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

/// O `env.beta.json` que gera os builds entrega exatamente estes sentinelas.
///
/// Sem uma guarda explícita o app trata o texto "preencha aqui" como
/// credencial de verdade: `isUsable` é `true` porque o campo não está vazio,
/// a seleção escolhe o provedor REAL e a geração tenta uma chamada de rede paga
/// para um host que não existe. O preview conceitual (mock), que é o
/// comportamento documentado sem credenciais reais, nunca acontece.
void main() {
  const apiKeyPlaceholder = 'COLE_SUA_CHAVE_AQUI';
  const workspacePlaceholder = 'COLE_SEU_WORKSPACE_ID_AQUI';

  group('AlibabaCloudPlaceholderGuard', () {
    test('reconhece ausência, vazio e os sentinelas do build', () {
      for (final sentinel in [
        null,
        '',
        '   ',
        apiKeyPlaceholder,
        workspacePlaceholder,
        'cole_sua_chave_aqui',
        'COLE_SEU_WORKSPACE_ID_AQUI',
        'PREENCHA_AQUI',
      ]) {
        expect(
          AlibabaCloudPlaceholderGuard.isSentinel(sentinel),
          isTrue,
          reason: 'deveria ser sentinela: $sentinel',
        );
      }
    });

    test('aceita valores de credencial reais', () {
      for (final real in ['sk-abc123', 'ws-9f8e7d6c', 'abcdef0123456789']) {
        expect(
          AlibabaCloudPlaceholderGuard.isReal(real),
          isTrue,
          reason: 'deveria ser real: $real',
        );
      }
    });
  });

  group('Alibaba Cloud — sentinelas de build não são credencial', () {
    test('a API key sentinela não é utilizável', () {
      const credential = AlibabaCloudCredential(apiKey: apiKeyPlaceholder);
      expect(
        credential.isUsable,
        isFalse,
        reason: 'o texto "$apiKeyPlaceholder" não é uma chave',
      );
    });

    test('uma chave real continua utilizável', () {
      const credential = AlibabaCloudCredential(apiKey: 'sk-real-123');
      expect(credential.isUsable, isTrue);
    });

    test('o workspace sentinela não é uma configuração', () {
      const config = AlibabaCloudVisualConfig(workspaceId: workspacePlaceholder);
      expect(
        config.isConfigured,
        isFalse,
        reason: 'o texto "$workspacePlaceholder" não é um workspace',
      );
    });

    test('um workspace real continua configurado', () {
      const config = AlibabaCloudVisualConfig(workspaceId: 'ws-123');
      expect(config.isConfigured, isTrue);
    });

    test('a seleção cai no mock com sentinelas (build de homologação)', () {
      final container = ProviderContainer(
        overrides: [
          alibabaCloudVisualConfigResolverProvider.overrideWithValue(
            const _FixedConfigResolver(
              AlibabaCloudVisualConfig(workspaceId: workspacePlaceholder),
            ),
          ),
          alibabaCloudSecretProviderProvider.overrideWithValue(
            const _FixedSecretProvider(
              AlibabaCloudCredential(apiKey: apiKeyPlaceholder),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final provider = container.read(visualRenderProvider);

      // O seletor precisa PERCEBER o sentinela, não apenas olhar o provider.
      if (provider is AlibabaCloudVisualRenderProvider) {
        fail(
          'o build de homologação escolheu o provedor REAL com sentinelas '
          '($apiKeyPlaceholder / $workspacePlaceholder): qualquer toque em '
          '"Gerar Imagem" dispara chamada de rede paga para host inexistente',
        );
      }
      expect(provider, isA<MockVisualRenderProvider>());
    });

    test('o adapter real recusa o sentinela sem tentar rede', () async {
      // Caminho direto: quem instancia o adapter com sentinelas recebe um erro
      // estruturado de configuração, nunca um POST para host inexistente.
      final provider = AlibabaCloudVisualRenderProvider(
        client: _ExplodingClient(),
        secretProvider: const _FixedSecretProvider(
          AlibabaCloudCredential(apiKey: apiKeyPlaceholder),
        ),
        configResolver: const _FixedConfigResolver(
          AlibabaCloudVisualConfig(workspaceId: workspacePlaceholder),
        ),
      );

      final response = await provider.render(_request());

      expect(response.isSuccess, isFalse);
      expect(response.error?.code, 'missing_config');
    });
  });
}

class _FixedConfigResolver implements AlibabaCloudVisualConfigResolver {
  const _FixedConfigResolver(this.config);

  final AlibabaCloudVisualConfig? config;

  @override
  AlibabaCloudVisualConfig? resolve() => config;
}

/// Qualquer uso de rede neste teste é falha: o adapter deve recusar antes.
class _ExplodingClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    throw StateError(
      'chamada de rede disparada para ${request.url.host} — o sentinela '
      'deveria ter sido recusado antes de qualquer requisição',
    );
  }
}

VisualRenderRequest _request() {
  return VisualRenderRequest(
    brief: VisualBrief(
      factual: const VisualBriefFactual(eventName: 'Evento teste'),
      elements: const [],
      direction: const VisualDirection(),
      prompt: 'Palco premium dourado',
    ),
  );
}

class _FixedSecretProvider implements AlibabaCloudSecretProvider {
  const _FixedSecretProvider(this.credential);

  final AlibabaCloudCredential? credential;

  @override
  AlibabaCloudCredential? resolve() => credential;
}
