import 'package:eventpro/features/visual_preview/data/alibaba_cloud_secret_provider.dart';
import 'package:eventpro/features/visual_preview/data/alibaba_cloud_visual_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AlibabaCloudVisualConfig', () {
    test('usar região Singapore e modelo wan2.7-image-pro por padrão', () {
      const config = AlibabaCloudVisualConfig(workspaceId: 'ws-123');

      expect(config.isConfigured, isTrue);
      expect(config.region, 'ap-southeast-1');
      expect(config.modelId, 'wan2.7-image-pro');
    });

    test('montar endpoint de geração na região Singapore', () {
      const config = AlibabaCloudVisualConfig(workspaceId: 'ws-123');

      expect(config.generationEndpoint, isA<Uri>());
      expect(
        config.generationEndpoint.host,
        'ws-123.ap-southeast-1.maas.aliyuncs.com',
      );
      expect(
        config.generationEndpoint.path,
        '/api/v1/services/aigc/multimodal-generation/generation',
      );
      expect(config.generationEndpoint.scheme, 'https');
    });

    test('respeitar região customizada', () {
      const config = AlibabaCloudVisualConfig(
        workspaceId: 'ws-123',
        region: 'cn-beijing',
      );

      expect(
        config.generationEndpoint.host,
        'ws-123.cn-beijing.maas.aliyuncs.com',
      );
    });

    test('workspace vazio não é configurado', () {
      const config = AlibabaCloudVisualConfig(workspaceId: '  ');

      expect(config.isConfigured, isFalse);
    });
  });

  group('EnvAlibabaCloudVisualConfigResolver', () {
    test('sem workspace definido retorna null (fail closed)', () {
      // O ambiente de teste não define ALIBABA_CLOUD_WORKSPACE_ID.
      const resolver = EnvAlibabaCloudVisualConfigResolver();

      expect(resolver.resolve(), isNull);
    });
  });

  group('AlibabaCloudCredential', () {
    test('credencial usável exige API key não vazia', () {
      expect(const AlibabaCloudCredential(apiKey: 'sk-test').isUsable, isTrue);
      expect(const AlibabaCloudCredential(apiKey: '  ').isUsable, isFalse);
      expect(const AlibabaCloudCredential(apiKey: '').isUsable, isFalse);
    });
  });

  group('LocalAlibabaCloudSecretProvider', () {
    test('sem API key definida retorna null (fail closed)', () {
      // O ambiente de teste não define ALIBABA_CLOUD_API_KEY.
      const provider = LocalAlibabaCloudSecretProvider();

      expect(provider.resolve(), isNull);
    });
  });
}
