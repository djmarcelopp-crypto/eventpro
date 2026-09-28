import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/quotes/pdf/utils/quote_pdf_value_sizer.dart';

void main() {
  group('QuotePdfValueSizer', () {
    test('valores de exemplo cabem em UMA linha (largura <= disponível)', () {
      const cases = ['R\$ 20.000,00', 'R\$ 100.000,00', 'R\$ 1.000.000,00'];

      for (final value in cases) {
        final size = QuotePdfValueSizer.fontSizeFor(value);
        final renderedWidth = QuotePdfValueSizer.widthAt(value, size);

        // Sempre dentro da largura disponível (com folga da margem).
        expect(
          renderedWidth,
          lessThanOrEqualTo(QuotePdfValueSizer.availableWidth),
          reason: '$value deve caber em uma linha',
        );
        // Mantém legibilidade: nunca abaixo do piso.
        expect(size, greaterThanOrEqualTo(QuotePdfValueSizer.minFontSize));
      }
    });

    test('valores menores mantêm a fonte premium (teto 20)', () {
      const short = 'R\$ 200,00';
      expect(
        QuotePdfValueSizer.fontSizeFor(short),
        QuotePdfValueSizer.maxFontSize,
      );

      // Âncora aprovada: R$ 20.000,00 já cabia em 1 linha @20pt. Mantém 20.
      expect(
        QuotePdfValueSizer.fontSizeFor('R\$ 20.000,00'),
        QuotePdfValueSizer.maxFontSize,
      );
    });

    test('valores grandes permanecem legíveis e dentro da largura', () {
      const value = 'R\$ 999.999,99';
      final size = QuotePdfValueSizer.fontSizeFor(value);
      expect(size, greaterThanOrEqualTo(QuotePdfValueSizer.minFontSize));
      expect(
        QuotePdfValueSizer.widthAt(value, size),
        lessThanOrEqualTo(QuotePdfValueSizer.availableWidth),
        reason: '$value deve caber em uma linha',
      );
    });

    test('tamanho reduz monotonicamente conforme o valor cresce', () {
      final short = QuotePdfValueSizer.fontSizeFor('R\$ 20.000,00');
      final large = QuotePdfValueSizer.fontSizeFor('R\$ 1.000.000,00');
      final huge = QuotePdfValueSizer.fontSizeFor('R\$ 1.000.000.000,00');

      expect(short, greaterThanOrEqualTo(large));
      expect(large, greaterThanOrEqualTo(huge));
    });
  });
}
