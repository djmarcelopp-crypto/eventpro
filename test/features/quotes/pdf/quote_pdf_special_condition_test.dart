import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/features/quotes/pdf/models/quote_pdf_special_condition.dart';

void main() {
  group('QuotePdfSpecialCondition (estrutura inerte)', () {
    test('preset none não representa condição aplicável', () {
      const condition = QuotePdfSpecialCondition();
      expect(condition.isEmpty, isTrue);
      expect(condition.effectivePercent, isNull);
    });

    test('presets fixos de 5% e 10% expõem o percentual', () {
      const five = QuotePdfSpecialCondition(
        preset: QuotePdfSpecialConditionPreset.fivePercent,
      );
      const ten = QuotePdfSpecialCondition(
        preset: QuotePdfSpecialConditionPreset.tenPercent,
      );
      expect(five.effectivePercent, 5);
      expect(ten.effectivePercent, 10);
      expect(five.isEmpty, isFalse);
    });

    test('percentual personalizado usa o valor informado', () {
      const custom = QuotePdfSpecialCondition(
        preset: QuotePdfSpecialConditionPreset.custom,
        customPercent: 7.5,
      );
      expect(custom.effectivePercent, 7.5);
    });
  });
}
