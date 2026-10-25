import 'package:eventpro/features/visual_preview/data/alibaba_cloud_cost_authorization.dart';
import 'package:eventpro/features/visual_preview/data/alibaba_cloud_secret_provider.dart';
import 'package:eventpro/features/visual_preview/data/alibaba_cloud_visual_config.dart';
import 'package:eventpro/features/visual_preview/data/alibaba_cloud_visual_render_provider.dart';
import 'package:eventpro/features/visual_preview/data/mock_visual_render_provider.dart';
import 'package:eventpro/features/visual_preview/providers/visual_preview_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('visualRenderProvider (seleção)', () {
    test('usa Alibaba Cloud quando workspace, chave e custo estão autorizados',
        () {
      final container = ProviderContainer(
        overrides: [
          alibabaCloudVisualConfigResolverProvider.overrideWithValue(
            _FixedConfigResolver(
              const AlibabaCloudVisualConfig(workspaceId: 'ws-123'),
            ),
          ),
          alibabaCloudSecretProviderProvider.overrideWithValue(
            _FixedSecretProvider(
              const AlibabaCloudCredential(apiKey: 'sk-test'),
            ),
          ),
          alibabaCloudCostAuthorizationProvider.overrideWithValue(
            const _FixedCostAuthorization(true),
          ),
        ],
      );
      addTearDown(container.dispose);

      final provider = container.read(visualRenderProvider);

      expect(provider, isA<AlibabaCloudVisualRenderProvider>());
    });

    test('usa mock quando o custo NÃO está autorizado (mesmo com chave real)',
        () {
      // A regra de custo: credencial configurada não é autorização de gasto.
      final container = ProviderContainer(
        overrides: [
          alibabaCloudVisualConfigResolverProvider.overrideWithValue(
            _FixedConfigResolver(
              const AlibabaCloudVisualConfig(workspaceId: 'ws-123'),
            ),
          ),
          alibabaCloudSecretProviderProvider.overrideWithValue(
            _FixedSecretProvider(
              const AlibabaCloudCredential(apiKey: 'sk-test'),
            ),
          ),
          alibabaCloudCostAuthorizationProvider.overrideWithValue(
            const _FixedCostAuthorization(false),
          ),
        ],
      );
      addTearDown(container.dispose);

      final provider = container.read(visualRenderProvider);

      expect(
        provider,
        isA<MockVisualRenderProvider>(),
        reason: 'sem ALIBABA_CLOUD_PAID_GENERATION=true nenhuma chamada paga '
            'pode ser disparada, mesmo com a chave presente',
      );
    });

    test('usa mock quando workspace está ausente', () {
      final container = ProviderContainer(
        overrides: [
          alibabaCloudVisualConfigResolverProvider.overrideWithValue(
            const _FixedConfigResolver(null),
          ),
          alibabaCloudSecretProviderProvider.overrideWithValue(
            _FixedSecretProvider(
              const AlibabaCloudCredential(apiKey: 'sk-test'),
            ),
          ),
          alibabaCloudCostAuthorizationProvider.overrideWithValue(
            const _FixedCostAuthorization(true),
          ),
        ],
      );
      addTearDown(container.dispose);

      final provider = container.read(visualRenderProvider);

      expect(provider, isA<MockVisualRenderProvider>());
    });

    test('usa mock quando a API key está ausente', () {
      final container = ProviderContainer(
        overrides: [
          alibabaCloudVisualConfigResolverProvider.overrideWithValue(
            _FixedConfigResolver(
              const AlibabaCloudVisualConfig(workspaceId: 'ws-123'),
            ),
          ),
          alibabaCloudSecretProviderProvider.overrideWithValue(
            const _FixedSecretProvider(null),
          ),
          alibabaCloudCostAuthorizationProvider.overrideWithValue(
            const _FixedCostAuthorization(true),
          ),
        ],
      );
      addTearDown(container.dispose);

      final provider = container.read(visualRenderProvider);

      expect(provider, isA<MockVisualRenderProvider>());
    });

    test('usa mock por padrão (sem overrides)', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final provider = container.read(visualRenderProvider);

      expect(provider, isA<MockVisualRenderProvider>());
    });
  });
}

class _FixedCostAuthorization implements AlibabaCloudCostAuthorization {
  const _FixedCostAuthorization(this.isAuthorized);

  @override
  final bool isAuthorized;
}

class _FixedConfigResolver implements AlibabaCloudVisualConfigResolver {
  const _FixedConfigResolver(this.config);

  final AlibabaCloudVisualConfig? config;

  @override
  AlibabaCloudVisualConfig? resolve() => config;
}

class _FixedSecretProvider implements AlibabaCloudSecretProvider {
  const _FixedSecretProvider(this.credential);

  final AlibabaCloudCredential? credential;

  @override
  AlibabaCloudCredential? resolve() => credential;
}
