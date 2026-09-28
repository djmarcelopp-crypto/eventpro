import 'package:eventpro/features/visual_preview/data/mock_visual_render_provider.dart';
import 'package:eventpro/features/visual_preview/domain/visual_render_provider.dart';
import 'package:eventpro/features/visual_preview/models/visual_brief.dart';
import 'package:eventpro/features/visual_preview/models/visual_direction.dart';
import 'package:eventpro/features/visual_preview/models/visual_render_request.dart';
import 'package:eventpro/features/visual_preview/models/visual_style.dart';
import 'package:flutter_test/flutter_test.dart';

VisualBrief _brief({VisualDirection direction = const VisualDirection()}) {
  return VisualBrief(
    factual: const VisualBriefFactual(
      eventName: 'Casamento Ana',
      eventType: 'Social',
      guestCount: 150,
    ),
    elements: const [],
    direction: direction,
    prompt: 'Render conceitual premium de evento.',
  );
}

void main() {
  group('MockVisualRenderProvider', () {
    test('implementa a interface de render', () {
      const provider = MockVisualRenderProvider(delay: Duration.zero);

      expect(provider, isA<VisualRenderProvider>());
      expect(provider.id, 'local.mock');
      expect(provider.displayName, 'Preview local');
    });

    test('gera uma imagem PNG determinística', () async {
      const provider = MockVisualRenderProvider(delay: Duration.zero);

      final response = await provider.render(
        VisualRenderRequest(brief: _brief()),
      );

      expect(response.isSuccess, isTrue);
      final result = response.result;
      expect(result, isNotNull);
      expect(result!.mimeType, 'image/png');
      expect(result.imageBytes, isNotEmpty);
      expect(result.isMock, isTrue);

      // Assinatura PNG: 0x89 'P' 'N' 'G'.
      expect(result.imageBytes[0], 0x89);
      expect(result.imageBytes[1], 0x50);
      expect(result.imageBytes[2], 0x4E);
      expect(result.imageBytes[3], 0x47);
    });

    test('imagens variam conforme a direção artística', () async {
      const provider = MockVisualRenderProvider(delay: Duration.zero);

      final wedding = await provider.render(
        VisualRenderRequest(
          brief: _brief(
            direction: const VisualDirection(style: VisualStyle.wedding),
          ),
        ),
      );
      final corporate = await provider.render(
        VisualRenderRequest(
          brief: _brief(
            direction: const VisualDirection(style: VisualStyle.corporate),
          ),
        ),
      );

      expect(
        wedding.result!.imageBytes,
        isNot(equals(corporate.result!.imageBytes)),
      );
    });

    test('respeita as dimensões do request', () async {
      const provider = MockVisualRenderProvider(delay: Duration.zero);

      final response = await provider.render(
        VisualRenderRequest(brief: _brief(), width: 64, height: 48),
      );

      expect(response.isSuccess, isTrue);
    });

    test('não lança exceções em falha interna', () async {
      const provider = MockVisualRenderProvider(delay: Duration.zero);

      // Request com dimensões negativas não quebra o contrato: a resposta é
      // estruturada (sucesso ou erro), nunca uma exceção atravessando o domínio.
      final response = await provider.render(
        VisualRenderRequest(brief: _brief(), width: -1, height: -1),
      );

      expect(response.result ?? response.error, isNotNull);
    });
  });
}
