import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/core/formatting/brazilian_date_format.dart';

void main() {
  group('BrazilianDateFormat', () {
    test('format renderiza DD/MM/AAAA com zeros à esquerda', () {
      expect(BrazilianDateFormat.format(DateTime(2026, 7, 30)), '30/07/2026');
      expect(BrazilianDateFormat.format(DateTime(2026, 1, 5)), '05/01/2026');
    });

    test('tryParse aceita 8 dígitos sem separadores', () {
      expect(BrazilianDateFormat.tryParse('30072026'), DateTime(2026, 7, 30));
    });

    test('tryParse aceita texto já formatado', () {
      expect(BrazilianDateFormat.tryParse('30/07/2026'), DateTime(2026, 7, 30));
    });

    test('tryParse rejeita texto parcial (ano incompleto)', () {
      expect(BrazilianDateFormat.tryParse('30/07'), isNull);
      expect(BrazilianDateFormat.tryParse('30/07/20'), isNull);
      expect(BrazilianDateFormat.tryParse(''), isNull);
    });

    test('tryParse rejeita dia ou mês zero', () {
      expect(BrazilianDateFormat.tryParse('00/07/2026'), isNull);
      expect(BrazilianDateFormat.tryParse('30/00/2026'), isNull);
    });

    test('tryParse rejeita datas inexistentes no calendário', () {
      expect(BrazilianDateFormat.tryParse('31/02/2026'), isNull);
      expect(BrazilianDateFormat.tryParse('31/04/2026'), isNull);
    });

    test('tryParse aceita 29/02 em ano bissexto e rejeita fora dele', () {
      expect(BrazilianDateFormat.tryParse('29/02/2024'), DateTime(2024, 2, 29));
      expect(BrazilianDateFormat.tryParse('29/02/2026'), isNull);
    });

    test(
      'hasCompleteDigits reconhece 8 dígitos independente de separadores',
      () {
        expect(BrazilianDateFormat.hasCompleteDigits('30072026'), isTrue);
        expect(BrazilianDateFormat.hasCompleteDigits('30/07/2026'), isTrue);
        expect(BrazilianDateFormat.hasCompleteDigits('30/07'), isFalse);
      },
    );
  });
}
