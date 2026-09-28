import 'package:eventpro/features/visual_preview/models/visual_brief.dart';
import 'package:eventpro/features/visual_preview/models/visual_direction.dart';
import 'package:eventpro/features/visual_preview/models/visual_scene.dart';
import 'package:eventpro/features/visual_preview/models/visual_scene_element.dart';
import 'package:eventpro/features/visual_preview/models/visual_style.dart';
import 'package:eventpro/features/visual_preview/services/visual_brief_builder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const builder = VisualBriefBuilder();

  VisualScene scene({
    String? eventName = 'Festival de Verão',
    String? eventType = 'Festival',
    String? venueName = 'Parque das Águas',
    int? guestCount = 2000,
    List<VisualSceneElement> elements = const [],
    VisualDirection direction = const VisualDirection(),
  }) {
    return VisualScene(
      eventName: eventName,
      eventType: eventType,
      venueName: venueName,
      guestCount: guestCount,
      elements: elements,
      direction: direction,
    );
  }

  group('VisualBriefBuilder', () {
    test('constrói contexto factual estruturado', () {
      final brief = builder.build(scene());

      expect(brief.factual, isA<VisualBriefFactual>());
      expect(brief.factual.eventName, 'Festival de Verão');
      expect(brief.factual.eventType, 'Festival');
      expect(brief.factual.venueName, 'Parque das Águas');
      expect(brief.factual.guestCount, 2000);
    });

    test('preserva os elementos do evento no brief', () {
      final brief = builder.build(
        scene(
          elements: const [
            VisualSceneElement(
              kind: VisualElementKind.stage,
              label: 'Palco principal',
              quantity: 1,
            ),
            VisualSceneElement(
              kind: VisualElementKind.ledPanel,
              label: 'Painel de LED',
              quantity: 2,
            ),
          ],
        ),
      );

      expect(brief.elements, hasLength(2));
      expect(brief.elements.first.kind, VisualElementKind.stage);
    });

    test('mantém a direção artística no brief', () {
      final direction = const VisualDirection(
        style: VisualStyle.corporate,
        atmosphere: VisualAtmosphere.corporate,
        environment: VisualEnvironment.indoor,
        moment: VisualMoment.day,
      );

      final brief = builder.build(scene(direction: direction));

      expect(brief.direction.style, VisualStyle.corporate);
      expect(brief.direction.moment, VisualMoment.day);
    });

    test('monta o prompt final estruturado com dados factuais', () {
      final brief = builder.build(scene());

      final prompt = brief.prompt;
      expect(prompt, contains('Festival de Verão'));
      expect(prompt, contains('Festival'));
      expect(prompt, contains('Parque das Águas'));
      expect(prompt, contains('2000 convidados'));
    });

    test('prompt inclui direção artística', () {
      final brief = builder.build(
        scene(direction: const VisualDirection(style: VisualStyle.wedding)),
      );

      expect(brief.prompt, contains('casamento'));
      expect(brief.prompt, contains('ambiente externo'));
    });

    test('prompt menciona elementos de produção quando presentes', () {
      final brief = builder.build(
        scene(
          elements: const [
            VisualSceneElement(
              kind: VisualElementKind.stage,
              label: 'Palco',
              quantity: 1,
            ),
            VisualSceneElement(
              kind: VisualElementKind.sound,
              label: 'Som',
              quantity: 4,
            ),
          ],
        ),
      );

      expect(brief.prompt, contains('palco'));
      expect(brief.prompt, contains('som'));
    });

    test('prompt com cena sem elementos é elegante e limpo', () {
      final brief = builder.build(scene(elements: const []));

      expect(brief.prompt, contains('elegante e limpa'));
    });

    test('prompt nunca contém termos técnicos de desenvolvimento', () {
      final brief = builder.build(scene());

      expect(brief.prompt, isNot(contains('TODO')));
      expect(brief.prompt, isNot(contains('mock')));
      expect(brief.prompt, isNot(contains('provider')));
      expect(brief.prompt, isNot(contains('Exception')));
    });

    test(
      'prompt usa linguagem de fidelidade inspirada (não espelho exato)',
      () {
        final brief = builder.build(scene());

        expect(
          brief.prompt,
          contains(
            'premium cinematic visualization inspired by the actual event '
            'equipment configuration',
          ),
        );
        expect(brief.prompt, contains('não inventar equipamentos'));
      },
    );

    test('prompt descreve direção cinematográfica premium', () {
      final brief = builder.build(scene());

      expect(brief.prompt, contains('volumetric lighting'));
      expect(brief.prompt, contains('materiais realistas'));
      expect(brief.prompt, contains('composição equilibrada'));
    });

    test('prompt evita aparência genérica de IA e vídeo game', () {
      final brief = builder.build(scene());

      expect(brief.prompt, contains('aparência cartoon ou de videogame'));
      expect(brief.prompt, contains('visual genérico de IA'));
    });

    test('cena sem dados gera fallback factual corporativo', () {
      final brief = builder.build(
        scene(
          eventName: null,
          eventType: null,
          venueName: null,
          guestCount: null,
        ),
      );

      expect(brief.prompt, contains('evento corporativo'));
    });
  });
}
