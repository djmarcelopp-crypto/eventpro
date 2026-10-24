import 'package:eventpro/features/financial/utils/money_in_words.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MoneyInWords.fromCents', () {
    test('cobre os valores básicos com concordância', () {
      expect(MoneyInWords.fromCents(0), 'zero reais');
      expect(MoneyInWords.fromCents(100), 'um real');
      expect(MoneyInWords.fromCents(200), 'dois reais');
      expect(MoneyInWords.fromCents(101), 'um real e um centavo');
      expect(MoneyInWords.fromCents(250), 'dois reais e cinquenta centavos');
      expect(MoneyInWords.fromCents(199), 'um real e noventa e nove centavos');
    });

    test('cobre centenas com a regra do "cem"', () {
      expect(MoneyInWords.fromCents(10000), 'cem reais');
      expect(
        MoneyInWords.fromCents(12345),
        'cento e vinte e três reais e quarenta e cinco centavos',
      );
      expect(
        MoneyInWords.fromCents(99900),
        'novecentos e noventa e nove reais',
      );
    });

    test('cobre milhares com a ligação "e" do português', () {
      expect(MoneyInWords.fromCents(100000), 'mil reais');
      expect(MoneyInWords.fromCents(120000), 'mil e duzentos reais');
      expect(
        MoneyInWords.fromCents(123400),
        'mil duzentos e trinta e quatro reais',
      );
      expect(MoneyInWords.fromCents(550000), 'cinco mil e quinhentos reais');
    });

    test('cobre milhões', () {
      expect(MoneyInWords.fromCents(100000000), 'um milhão de reais');
    });
  });

  group('MoneyInWords.integerToWords', () {
    test('dezenas e unidades', () {
      expect(MoneyInWords.integerToWords(10), 'dez');
      expect(MoneyInWords.integerToWords(16), 'dezesseis');
      expect(MoneyInWords.integerToWords(21), 'vinte e um');
      expect(MoneyInWords.integerToWords(90), 'noventa');
    });

    test('valores compostos', () {
      expect(MoneyInWords.integerToWords(1000), 'mil');
      expect(MoneyInWords.integerToWords(1001), 'mil e um');
      expect(MoneyInWords.integerToWords(2000000), 'dois milhões');
      expect(
        MoneyInWords.integerToWords(2500000),
        'dois milhões e quinhentos mil',
      );
    });
  });
}
