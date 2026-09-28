import 'package:eventpro/features/visual_preview/models/visual_scene_element.dart';
import 'package:eventpro/features/visual_preview/services/visual_element_classifier.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const classifier = VisualElementClassifier();

  group('VisualElementClassifier', () {
    test('classifica palco', () {
      expect(
        classifier.classifyByText('Palco principal 8x4'),
        VisualElementKind.stage,
      );
      expect(
        classifier.classifyByText('Tablado para banda'),
        VisualElementKind.stage,
      );
    });

    test('classifica painel de LED', () {
      expect(
        classifier.classifyByText('Painel de LED 3x2'),
        VisualElementKind.ledPanel,
      );
      expect(
        classifier.classifyByText('Tela de LED'),
        VisualElementKind.ledPanel,
      );
    });

    test('classifica som', () {
      expect(
        classifier.classifyByText('Caixa de som 15"'),
        VisualElementKind.sound,
      );
      expect(
        classifier.classifyByText('Mesa de som digital'),
        VisualElementKind.sound,
      );
      expect(
        classifier.classifyByText('Microfone sem fio'),
        VisualElementKind.sound,
      );
    });

    test('classifica iluminação', () {
      expect(
        classifier.classifyByText('Moving head LED'),
        VisualElementKind.lighting,
      );
      expect(
        classifier.classifyByText('Par LED 18x12W'),
        VisualElementKind.lighting,
      );
    });

    test('classifica mobiliário', () {
      expect(
        classifier.classifyByText('Mesa redonda para 8'),
        VisualElementKind.furniture,
      );
      expect(
        classifier.classifyByText('Sofá lounge'),
        VisualElementKind.furniture,
      );
    });

    test('classifica decoração', () {
      expect(
        classifier.classifyByText('Arranjo floral de centro de mesa'),
        VisualElementKind.decoration,
      );
    });

    test('classifica DJ', () {
      expect(classifier.classifyByText('DJ Marcelo PP'), VisualElementKind.dj);
    });

    test('classifica estruturas', () {
      expect(
        classifier.classifyByText('Estrutura metálica de cobertura'),
        VisualElementKind.structure,
      );
      expect(
        classifier.classifyByText('Gerador de energia 80kVA'),
        VisualElementKind.structure,
      );
    });

    test('classifica transporte', () {
      expect(
        classifier.classifyByText('Transporte de equipamentos'),
        VisualElementKind.transport,
      );
    });

    test('ignora acentuação e caixa', () {
      expect(
        classifier.classifyByText('ILUMINAÇÃO'),
        VisualElementKind.lighting,
      );
      expect(
        classifier.classifyByText('Decoração premium'),
        VisualElementKind.decoration,
      );
    });

    test('desconhecido vira other', () {
      expect(
        classifier.classifyByText('Kit de emergência'),
        VisualElementKind.other,
      );
      expect(classifier.classifyByText(null), VisualElementKind.other);
      expect(classifier.classifyByText(''), VisualElementKind.other);
    });

    test('classifica por categoria de equipamento', () {
      expect(
        classifier.classifyByCategory('Iluminação'),
        VisualElementKind.lighting,
      );
      expect(classifier.classifyByCategory('Som'), VisualElementKind.sound);
    });
  });
}
