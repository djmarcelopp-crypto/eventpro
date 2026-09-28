import 'package:eventpro/features/assistant/domain/play_agenda_tools/play_agenda_tools.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = PlayAgendaPeriodParser();

  group('FEATURE-025 PlayAgendaPeriodParser', () {
    test('"depois das 20h" vai das 20h ao fim do dia', () {
      final period = parser.parse('Estou livre dia 27 depois das 20h?');

      expect(period, isNotNull);
      expect(period!.startMinutes, 20 * 60);
      expect(period.endMinutes, PlayAgendaPeriod.minutesPerDay);
    });

    test('"a partir das 19h30" preserva os minutos', () {
      final period = parser.parse('tenho algo a partir das 19h30?');

      expect(period!.startMinutes, 19 * 60 + 30);
      expect(period.endMinutes, PlayAgendaPeriod.minutesPerDay);
    });

    test('"até as 18h" vai do início do dia até 18h', () {
      final period = parser.parse('o que tenho até as 18h');

      expect(period!.startMinutes, 0);
      expect(period.endMinutes, 18 * 60);
    });

    test('"das 20h às 23h" é uma janela fechada', () {
      final period = parser.parse('bloqueie das 20h às 23h');

      expect(period!.startMinutes, 20 * 60);
      expect(period.endMinutes, 23 * 60);
    });

    test('"entre 20h e 23h" também é uma janela fechada', () {
      final period = parser.parse('estou livre entre 20h e 23h?');

      expect(period!.startMinutes, 20 * 60);
      expect(period.endMinutes, 23 * 60);
    });

    test('horário isolado vira uma faixa de 1 hora, nunca o dia inteiro', () {
      final period = parser.parse('tenho algo às 20h?');

      expect(period!.startMinutes, 20 * 60);
      expect(period.endMinutes, 21 * 60);
      expect(period.isFullDay, isFalse);
    });

    test('"20:30" também é reconhecido', () {
      final period = parser.parse('estou livre 20:30?');

      expect(period!.startMinutes, 20 * 60 + 30);
    });

    test('a data sozinha não é confundida com horário', () {
      expect(parser.parse('o que tenho dia 27?'), isNull);
      expect(parser.parse('O que tenho hoje?'), isNull);
      expect(parser.parse('o que tenho no sábado?'), isNull);
    });

    test('horário composto com o dia gera o intervalo real', () {
      final period = parser.parse('depois das 20h')!;
      final interval = period.onDay(DateTime(2026, 9, 27));

      expect(interval.start, DateTime(2026, 9, 27, 20));
      expect(interval.end, DateTime(2026, 9, 28, 0));
    });

    test('toDeterministicMap não expõe dados sensíveis', () {
      final period = parser.parse('depois das 20h')!;

      expect(period.toDeterministicMap(), {
        'startMinutes': 1200,
        'endMinutes': 1440,
        'fullDay': false,
      });
    });
  });
}
