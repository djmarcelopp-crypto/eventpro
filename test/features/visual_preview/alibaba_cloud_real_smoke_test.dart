import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:eventpro/features/visual_preview/data/alibaba_cloud_cost_authorization.dart';
import 'package:eventpro/features/visual_preview/data/alibaba_cloud_placeholder_guard.dart';
import 'package:eventpro/features/visual_preview/data/alibaba_cloud_visual_render_provider.dart';
import 'package:eventpro/features/visual_preview/models/visual_direction.dart';
import 'package:eventpro/features/visual_preview/models/visual_render_request.dart';
import 'package:eventpro/features/visual_preview/models/visual_scene.dart';
import 'package:eventpro/features/visual_preview/models/visual_scene_element.dart';
import 'package:eventpro/features/visual_preview/models/visual_style.dart';
import 'package:eventpro/features/visual_preview/services/visual_brief_builder.dart';

/// PRIMEIRO TESTE REAL CONTROLADO — Alibaba Cloud Model Studio / Wan 2.7.
///
/// Diferente dos testes com MockClient (Foundation), este teste exercita a
/// composição REAL de runtime do app:
///
///   AlibabaCloudVisualRenderProvider (ALIBABA_CLOUD_API_KEY +
///   ALIBABA_CLOUD_WORKSPACE_ID via --dart-define-from-file=env.alibaba.json)
///   → POST de geração → parse da URL → download dos bytes → PNG no disco.
///
/// Executa apenas quando a configuração está preparada **e o custo está
/// autorizado**, ex.:
///
///   flutter test test/features/visual_preview/alibaba_cloud_real_smoke_test.dart \
///     --dart-define-from-file=env.alibaba.json
///
/// As credenciais vêm do arquivo local não versionado (`env.alibaba.json`) —
/// nunca de um valor colado em chat, issue ou commit.
///
/// Garantias desta fase (teste isolado e controlado):
///   * UMA única chamada de geração (n = 1) — sem loop, sem retry automático;
///   * perfil premium: thinking_mode = true, watermark = false, 1920x1080;
///   * a API key NUNCA é impressa nem incluída em assertions/relatórios;
///   * o resultado é salvo em build/evidence_alibaba/primeiro_teste_real.png
///     para inspeção visual do PO.
bool _runtimePrepared() {
  const apiKey = String.fromEnvironment('ALIBABA_CLOUD_API_KEY');
  const workspaceId = String.fromEnvironment('ALIBABA_CLOUD_WORKSPACE_ID');
  // Mesmas guardas da produção: sentinela de preenchimento não é credencial e
  // um teste que gasta dinheiro exige autorização explícita de custo.
  return AlibabaCloudPlaceholderGuard.isReal(apiKey) &&
      AlibabaCloudPlaceholderGuard.isReal(workspaceId) &&
      const EnvAlibabaCloudCostAuthorization().isAuthorized;
}

/// Cena premium de exemplo alimentando o builder REAL do OPPER PRO — os dados
/// são análogos aos que um orçamento de casamento premium carregaria.
VisualScene _premiumWeddingScene() {
  return VisualScene(
    eventName: 'Casamento Sofia & Rafael',
    eventType: 'Casamento premium',
    venueName: 'Salão Villa Aurora',
    guestCount: 250,
    elements: const [
      VisualSceneElement(
        kind: VisualElementKind.stage,
        label: 'Palco principal 8m',
        quantity: 1,
      ),
      VisualSceneElement(
        kind: VisualElementKind.ledPanel,
        label: 'Painel de LED 6x3m',
        quantity: 1,
      ),
      VisualSceneElement(
        kind: VisualElementKind.lighting,
        label: 'Iluminação cênica',
        quantity: 1,
      ),
      VisualSceneElement(
        kind: VisualElementKind.sound,
        label: 'Sistema de som',
        quantity: 1,
      ),
      VisualSceneElement(
        kind: VisualElementKind.decoration,
        label: 'Decoração floral',
        quantity: 1,
      ),
      VisualSceneElement(
        kind: VisualElementKind.furniture,
        label: 'Mobiliário lounge',
        quantity: 1,
      ),
    ],
    direction: const VisualDirection(
      style: VisualStyle.wedding,
      environment: VisualEnvironment.indoor,
      moment: VisualMoment.night,
      atmosphere: VisualAtmosphere.elegant,
    ),
  );
}

void main() {
  test(
    'primeiro teste real: wan2.7-image-pro gera a imagem premium do evento',
    () async {
      // Exercita a composição real: provider com resolvers de ambiente.
      final provider = AlibabaCloudVisualRenderProvider(client: http.Client());

      // O brief é montado pelo builder real a partir da cena do evento.
      final brief = const VisualBriefBuilder().build(_premiumWeddingScene());

      final response = await provider.render(
        // Dimensão de apresentação 16:9 dentro da faixa oficial suportada
        // pelo wan2.7-image-pro (768..4096, proporção 1:8–8:1).
        VisualRenderRequest(brief: brief, width: 1920, height: 1080),
      );

      expect(
        response.isSuccess,
        isTrue,
        reason:
            'esperava sucesso do wan2.7-image-pro; erro=${response.error?.code}',
      );
      expect(response.error, isNull);
      final result = response.result!;
      expect(result.isMock, isFalse);
      expect(result.mimeType, 'image/png');
      expect(result.imageBytes.length, greaterThan(1000));

      // Valida assinatura PNG e salva a evidência para inspeção visual.
      expect(_isPng(result.imageBytes), isTrue);

      final outputDir = Directory('build/evidence_alibaba');
      outputDir.createSync(recursive: true);
      final outputFile = File('${outputDir.path}/primeiro_teste_real.png');
      outputFile.writeAsBytesSync(result.imageBytes);

      // ignore: avoid_print
      print('Evidência salva em: ${outputFile.path}');
    },
    skip: _runtimePrepared()
        ? false
        : 'Ambiente sem credencial real e/ou sem autorização de custo — '
              'preencha env.alibaba.json (não versionado) com '
              'ALIBABA_CLOUD_API_KEY, ALIBABA_CLOUD_WORKSPACE_ID e '
              'ALIBABA_CLOUD_PAID_GENERATION=true, e rode com '
              '--dart-define-from-file=env.alibaba.json.',
    timeout: const Timeout(Duration(minutes: 5)),
  );
}

bool _isPng(Uint8List bytes) {
  if (bytes.length < 8) return false;
  const signature = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
  for (var i = 0; i < signature.length; i++) {
    if (bytes[i] != signature[i]) return false;
  }
  return true;
}
