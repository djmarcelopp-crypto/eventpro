import 'package:eventpro/features/visual_preview/data/alibaba_cloud_cost_authorization.dart';
import 'package:eventpro/features/visual_preview/data/alibaba_cloud_secret_provider.dart';
import 'package:eventpro/features/visual_preview/data/alibaba_cloud_visual_config.dart';
import 'package:eventpro/features/visual_preview/data/alibaba_cloud_visual_render_provider.dart';
import 'package:eventpro/features/visual_preview/data/mock_visual_render_provider.dart';
import 'package:eventpro/features/visual_preview/providers/visual_preview_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Sonda de enlace do arquivo de ambiente — **sem rede e sem geração**.
///
/// Prova que o caminho `defines do build → providers de produção → seleção do
/// provedor` funciona de ponta a ponta, e falha fechado quando os defines não
/// vêm. Este teste **não chama `render()`**: nenhuma requisição é feita, logo
/// não há custo e nenhuma imagem real é gerada.
///
/// Rodar as duas metades da prova:
///
///   # 1. sem defines → falha fechada (provedor conceitual)
///   flutter test test/features/visual_preview/alibaba_cloud_env_wiring_test.dart
///
///   # 2. com defines de teste → a corrente inteira acende
///   flutter test test/features/visual_preview/alibaba_cloud_env_wiring_test.dart \
///     --dart-define=ALIBABA_CLOUD_API_KEY=sk-wiring-probe \
///     --dart-define=ALIBABA_CLOUD_WORKSPACE_ID=ws-wiring-probe \
///     --dart-define=ALIBABA_CLOUD_PAID_GENERATION=true
///
/// A chave usada na segunda metade é **fictícia** e só existe na linha de
/// comando do teste: ela prova o enlace, não uma geração real.
void main() {
  const probeKey = 'sk-wiring-probe';
  const probeWorkspace = 'ws-wiring-probe';

  final credential = const LocalAlibabaCloudSecretProvider().resolve();
  final config = const EnvAlibabaCloudVisualConfigResolver().resolve();
  final authorized = const EnvAlibabaCloudCostAuthorization().isAuthorized;
  final hasProbeDefines =
      credential?.apiKey == probeKey && config?.workspaceId == probeWorkspace;

  group('enlace do env de imagem (sem rede)', () {
    test('sem defines: a corrente fica fechada e o provedor é o conceitual', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final provider = container.read(visualRenderProvider);
      if (hasProbeDefines) {
        // Rodando a metade 2 (com defines de teste) o comportamento esperado se
        // inverte — é o inverso exato do estado fechado, e nada é chamado.
        expect(provider, isA<AlibabaCloudVisualRenderProvider>());
        return;
      }
      expect(
        provider,
        isA<MockVisualRenderProvider>(),
        reason: 'sem defines o app não pode tocar o provedor pago',
      );
    });

    test(
      'com defines: credencial, workspace e custo chegam aos providers reais',
      () {
        // Metade 2 da prova: só roda quando as flags são passadas. Sem elas o
        // corpo é informativo, nunca um falso positivo de sucesso.
        if (!hasProbeDefines) {
          expect(
            credential,
            isNull,
            reason: 'sem --dart-define a credencial precisa ser nula',
          );
          expect(
            config,
            isNull,
            reason: 'sem --dart-define o workspace precisa ser nulo',
          );
          expect(
            authorized,
            isFalse,
            reason: 'sem --dart-define o custo precisa estar NEGADO',
          );
          return;
        }

        expect(credential, isNotNull);
        expect(credential!.isUsable, isTrue);
        expect(credential.apiKey, probeKey);
        expect(config, isNotNull);
        expect(config!.workspaceId, probeWorkspace);
        expect(config!.region, 'ap-southeast-1');
        expect(config!.modelId, 'wan2.7-image-pro');
        expect(authorized, isTrue);
        // O endpoint de geração é derivado do workspace lido do arquivo.
        expect(
          config!.generationEndpoint.toString(),
          'https://ws-wiring-probe.ap-southeast-1.maas.aliyuncs.com'
          '/api/v1/services/aigc/multimodal-generation/generation',
        );

        // A seleção de produção escolhe o provedor real — mas nada é chamado.
        final container = ProviderContainer();
        addTearDown(container.dispose);
        expect(
          container.read(visualRenderProvider),
          isA<AlibabaCloudVisualRenderProvider>(),
        );
      },
    );
  });
}
