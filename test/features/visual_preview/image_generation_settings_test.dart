import 'dart:io';

import 'package:eventpro/features/visual_preview/data/image_generation_settings.dart';
import 'package:flutter_test/flutter_test.dart';

/// A configuração de imagem é o **gate de custo** da feature.
///
/// Os testes aqui travam as decisões que impedem gasto acidental:
/// provedor escolhido explicitamente (nunca inferido por "qual credencial
/// existe"), autorização de gasto só com `true` literal, endpoint só `https`
/// real, e tamanho sempre dentro da lista documentada do fornecedor.
void main() {
  group('ImageGenerationProviderId.parse', () {
    test('reconhece os provedores nomeados, tolerando caixa e espaço', () {
      expect(
        ImageGenerationProviderId.parse('openai'),
        ImageGenerationProviderId.openai,
      );
      expect(
        ImageGenerationProviderId.parse('  Alibaba  '),
        ImageGenerationProviderId.alibaba,
      );
    });

    test('desconhecido ou ausente cai em none (fail-closed)', () {
      for (final raw in [null, '', '   ', 'gpt-image', 'openia', '1']) {
        expect(
          ImageGenerationProviderId.parse(raw),
          ImageGenerationProviderId.none,
          reason: 'deveria ser none: $raw',
        );
      }
    });
  });

  group('gate de custo', () {
    test('apenas o literal true autoriza o gasto', () {
      expect(ImageGenerationSettings.parseAuthorization('true'), isTrue);
      expect(ImageGenerationSettings.parseAuthorization(' TRUE '), isTrue);
      for (final raw in [null, '', 'false', '1', 'sim', 'yes', 'autorizado']) {
        expect(
          ImageGenerationSettings.parseAuthorization(raw),
          isFalse,
          reason: 'não deveria autorizar: $raw',
        );
      }
    });

    test('canSpend exige provedor configurado E autorização explícita', () {
      final ready = ImageGenerationSettings(
        provider: ImageGenerationProviderId.openai,
        paidGenerationAuthorized: true,
        openAiEndpoint: Uri.parse(
          'https://abcdefgh.supabase.co/functions/v1/djproai-image',
        ),
      );
      expect(ready.canSpend, isTrue);

      expect(ready.copyWith(paidGenerationAuthorized: false).canSpend, isFalse);
      expect(ready.copyWith(provider: ImageGenerationProviderId.none).canSpend,
          isFalse);
      expect(
        ready
            .copyWith(provider: ImageGenerationProviderId.alibaba)
            .canSpend,
        isFalse,
      );
    });

    test('sem endpoint não está configurado, mesmo com provedor escolhido', () {
      final settings = ImageGenerationSettings(
        provider: ImageGenerationProviderId.openai,
        paidGenerationAuthorized: true,
      );
      expect(settings.isOpenAiConfigured, isFalse);
      expect(settings.canSpend, isFalse);
    });
  });

  group('deriveImageEndpointFrom', () {
    test('troca o sufixo do backend de modelo pelo backend de imagem', () {
      final derived = ImageGenerationSettings.deriveImageEndpointFrom(
        'https://abcdefgh.supabase.co/functions/v1/djproai-model',
      );
      expect(
        derived.toString(),
        'https://abcdefgh.supabase.co/functions/v1/djproai-image',
      );
    });

    test('não deriva de sentinela, de http ou de caminho inesperado', () {
      for (final raw in [
        'https://SEU-PROJETO.supabase.co/functions/v1/djproai-model',
        'http://abcdefgh.supabase.co/functions/v1/djproai-model',
        'https://abcdefgh.supabase.co/functions/v1/djproai-image',
        'https://abcdefgh.supabase.co/functions/v1/',
        '',
        null,
      ]) {
        expect(
          ImageGenerationSettings.deriveImageEndpointFrom(raw),
          isNull,
          reason: 'não deveria derivar de: $raw',
        );
      }
    });
  });

  group('sizeFor', () {
    test('converte dimensões do domínio para os tamanhos documentados', () {
      expect(ImageGenerationSettings.sizeFor(1024, 1024), '1024x1024');
      expect(ImageGenerationSettings.sizeFor(1280, 1024), '1536x1024');
      expect(ImageGenerationSettings.sizeFor(1024, 1536), '1024x1536');
      expect(ImageGenerationSettings.sizeFor(512, 512), '1024x1024');
      expect(ImageGenerationSettings.sizeFor(1920, 1080), '1536x1024');
    });

    test('nunca devolve um tamanho fora da lista suportada', () {
      for (final width in [1, 512, 1024, 1536, 4096]) {
        for (final height in [1, 512, 1024, 1536, 4096]) {
          expect(
            ImageGenerationSettings.supportedSizes,
            contains(ImageGenerationSettings.sizeFor(width, height)),
            reason: 'par inválido: $width x $height',
          );
        }
      }
    });
  });

  group('estimativa de custo', () {
    test('existe uma estimativa para cada qualidade suportada', () {
      for (final quality in ImageGenerationSettings.supportedQualities) {
        expect(
          ImageGenerationSettings.estimatedCostUsdFor(quality),
          isNotNull,
          reason: 'qualidade sem estimativa: $quality',
        );
      }
    });

    test('qualidade desconhecida não inventa preço', () {
      expect(ImageGenerationSettings.estimatedCostUsdFor('ultra'), isNull);
      expect(
        ImageGenerationSettings.costEstimateLabelPt('ultra'),
        contains('indisponível'),
      );
    });

    test('o rótulo de custo deixa claro que é estimativa, não fatura', () {
      final label = ImageGenerationSettings.costEstimateLabelPt('medium');
      expect(label, contains('0.042'));
      expect(label, contains('não é fatura'));
    });
  });

  group('EnvImageGenerationSettingsResolver.resolveFrom', () {
    ImageGenerationSettings resolve({
      String provider = 'openai',
      String authorization = 'true',
      String endpoint = 'https://abcdefgh.supabase.co/functions/v1/djproai-image',
      String model = '',
      String quality = '',
      String modelEndpoint = '',
    }) {
      return EnvImageGenerationSettingsResolver.resolveFrom(
        providerRaw: provider,
        authorizationRaw: authorization,
        endpointRaw: endpoint,
        modelRaw: model,
        qualityRaw: quality,
        modelEndpointRaw: modelEndpoint,
      );
    }

    test('build completo e autorizado libera o gasto', () {
      final settings = resolve();

      expect(settings.provider, ImageGenerationProviderId.openai);
      expect(settings.paidGenerationAuthorized, isTrue);
      expect(settings.isOpenAiConfigured, isTrue);
      expect(settings.canSpend, isTrue);
      expect(settings.openAiModel, ImageGenerationSettings.defaultOpenAiModel);
      expect(
        settings.openAiQuality,
        ImageGenerationSettings.defaultOpenAiQuality,
      );
    });

    test('sem autorização de custo nada é liberado', () {
      final settings = resolve(authorization: '');
      expect(settings.isOpenAiConfigured, isTrue);
      expect(settings.canSpend, isFalse);
    });

    test('sentinela no endpoint explícito cai para a derivação, se houver',
        () {
      final settings = resolve(
        endpoint: 'https://SEU-PROJETO.supabase.co/functions/v1/djproai-image',
        modelEndpoint:
            'https://abcdefgh.supabase.co/functions/v1/djproai-model',
      );

      expect(
        settings.openAiEndpoint.toString(),
        'https://abcdefgh.supabase.co/functions/v1/djproai-image',
      );
    });

    test('sentinela no endpoint sem modelo real deixa o provedor incompleto',
        () {
      final settings = resolve(
        endpoint: 'https://SEU-PROJETO.supabase.co/functions/v1/djproai-image',
        modelEndpoint: 'https://SEU-PROJETO.supabase.co/functions/v1/x',
      );

      expect(settings.openAiEndpoint, isNull);
      expect(settings.canSpend, isFalse);
    });

    test('modelo e qualidade entram normalizados, com fallback documentado', () {
      expect(resolve(model: '  Gpt-Image-1 ').openAiModel, 'Gpt-Image-1');
      expect(resolve(model: '').openAiModel, 'gpt-image-1');

      expect(resolve(quality: 'HIGH').openAiQuality, 'high');
      // Qualidade fora da lista não vira uma escolha silenciosa do fornecedor.
      expect(resolve(quality: 'ultra').openAiQuality, 'medium');
    });

    test('provedor Alibaba não é usado como substituto silencioso da OpenAI',
        () {
      final settings = resolve(provider: 'alibaba');

      expect(settings.provider, ImageGenerationProviderId.alibaba);
      expect(settings.isOpenAiConfigured, isFalse);
      expect(settings.canSpend, isFalse);
    });

    test('nomes dos defines expostos batem com o arquivo de ambiente', () {
      expect(EnvImageGenerationSettingsResolver.providerDefineName,
          'IMAGE_PROVIDER');
      expect(EnvImageGenerationSettingsResolver.authorizationDefineName,
          'IMAGE_PAID_GENERATION');
      expect(EnvImageGenerationSettingsResolver.endpointDefineName,
          'DJPROAI_IMAGE_ENDPOINT');
      expect(EnvImageGenerationSettingsResolver.modelDefineName,
          'OPENAI_IMAGE_MODEL');
      expect(EnvImageGenerationSettingsResolver.qualityDefineName,
          'OPENAI_IMAGE_QUALITY');
    });
  });

  /// A estimativa exibida ao usuário e o teto aplicado pelo servidor saem de
  /// tabelas diferentes, escritas em linguagens diferentes. Se elas divergirem,
  /// o usuário confirma um gasto vendo um número que não é o que o backend vai
  /// cobrar/avaliar. Esta comparação lê a tabela do servidor e a cruza com a do
  /// cliente — a única forma de detectar a divergência sem um deploy.
  group('tabela de custo do cliente × tabela do servidor', () {
    final source = File(
      'supabase/functions/djproai-image/index.ts',
    ).readAsStringSync();

    double serverEstimate(String quality) {
      // Ancorado na tabela de SAÍDA: a de texto de entrada também tem a chave
      // "gpt-image-1", e ler a errada faria o teste comparar grandeza diferente.
      final outputTable = RegExp(
        r'outputUsdPerMillionTokens[^=]*=\s*\{([^}]*)\}',
      ).firstMatch(source)!.group(1)!;
      final usdPerMillion = double.parse(
        RegExp(r'"gpt-image-1":\s*([\d.]+)').firstMatch(outputTable)!.group(1)!,
      );
      final tokens = int.parse(
        RegExp(
          '$quality:\\s*\\{\\s*"1024x1024":\\s*(\\d+)',
        ).firstMatch(source)!.group(1)!,
      );
      return tokens * usdPerMillion / 1000000;
    }

    test('todo preço exibido bate com o que o servidor calcula (1024x1024)', () {
      for (final quality in ImageGenerationSettings.supportedQualities) {
        final client = ImageGenerationSettings.estimatedCostUsdPerImage[quality];
        expect(client, isNotNull, reason: 'falta a qualidade $quality');

        final server = serverEstimate(quality);
        // Tolerância de US$ 0,001: a tabela pública da OpenAI é arredondada
        // (high: US$ 0,167 publicado × US$ 0,1664 calculado por tokens). Uma
        // divergência real — preço ou contagem de tokens errada — é ordens de
        // magnitude maior que isso.
        expect(
          client,
          closeTo(server, 0.001),
          reason:
              'A estimativa mostrada ao usuário ($quality) não corresponde à '
              'tabela do servidor em djproai-image/index.ts.',
        );
      }
    });

    test('a tabela do cliente é só do formato quadrado', () {
      expect(
        ImageGenerationSettings.sizeFor(1024, 1024),
        '1024x1024',
        reason: 'A estimativa é válida apenas para o formato quadrado.',
      );
      // A tabela do servidor precifica retrato/paisagem mais caro; a do cliente
      // não. O teste acima trava a lista; este trava a intenção.
      expect(
        ImageGenerationSettings.estimatedCostUsdPerImage.length,
        ImageGenerationSettings.supportedQualities.length,
      );
    });
  });
}
