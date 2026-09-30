// CP-3 (v36) — enumeração dos dias abrangidos e busca do horário de um dia.
//
// Estes dois helpers são a base do fatiamento por dia: [coveredCivilDates]
// decide QUAIS dias existem, e [dayTimeFor] decide QUAIS horários cada um usa.
import 'package:eventpro/features/quotes/models/quote_event_day_time.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('QuoteEventSnapshot.coveredCivilDates', () {
    test('sem data não enumera nada', () {
      expect(QuoteEventSnapshot.empty.coveredCivilDates(), isEmpty);
    });

    test('evento de um dia enumera exatamente o seu dia', () {
      final days = QuoteEventSnapshot(
        date: DateTime(2026, 11, 7),
      ).coveredCivilDates();

      expect(days, equals([DateTime(2026, 11, 7)]));
    });

    test('evento de dois dias enumera os dois', () {
      final days = QuoteEventSnapshot(
        date: DateTime(2026, 11, 7),
        endDate: DateTime(2026, 11, 8),
      ).coveredCivilDates();

      expect(days, equals([DateTime(2026, 11, 7), DateTime(2026, 11, 8)]));
    });

    test('evento de 15 dias enumera 15 dias consecutivos', () {
      final days = QuoteEventSnapshot(
        date: DateTime(2026, 11, 1),
        endDate: DateTime(2026, 11, 15),
      ).coveredCivilDates();

      expect(days, hasLength(15));
      expect(days.first, DateTime(2026, 11, 1));
      expect(days.last, DateTime(2026, 11, 15));
      for (var i = 1; i < days.length; i++) {
        expect(
          days[i].difference(days[i - 1]).inDays,
          1,
          reason: 'nenhum dia intermediário pode faltar',
        );
      }
    });

    test('atravessa a virada de mês e de ano', () {
      final days = QuoteEventSnapshot(
        date: DateTime(2026, 12, 30),
        endDate: DateTime(2027, 1, 2),
      ).coveredCivilDates();

      expect(days, hasLength(4));
      expect(days[1], DateTime(2026, 12, 31));
      expect(days[2], DateTime(2027, 1, 1));
      expect(days[3], DateTime(2027, 1, 2));
    });

    test('endDate igual a date enumera um único dia', () {
      final days = QuoteEventSnapshot(
        date: DateTime(2026, 11, 7),
        endDate: DateTime(2026, 11, 7),
      ).coveredCivilDates();

      expect(days, hasLength(1));
    });

    test('endDate anterior a date enumera um único dia', () {
      final days = QuoteEventSnapshot(
        date: DateTime(2026, 11, 7),
        endDate: DateTime(2026, 11, 5),
      ).coveredCivilDates();

      expect(days, equals([DateTime(2026, 11, 7)]));
    });

    test('datas com hora são normalizadas para meia-noite civil', () {
      final days = QuoteEventSnapshot(
        date: DateTime(2026, 11, 7, 18, 30),
        endDate: DateTime(2026, 11, 8, 2, 15),
      ).coveredCivilDates();

      expect(days, equals([DateTime(2026, 11, 7), DateTime(2026, 11, 8)]));
    });

    test('faixa absurda é truncada no teto, a partir do início', () {
      final days = QuoteEventSnapshot(
        date: DateTime(2026, 1, 1),
        endDate: DateTime(2099, 1, 1),
      ).coveredCivilDates();

      expect(days, hasLength(QuoteEventSnapshot.maxCoveredCivilDates));
      expect(
        days.first,
        DateTime(2026, 1, 1),
        reason: 'o truncamento preserva os primeiros dias, que são os reais',
      );
    });

    test('o teto pode ser reduzido pelo chamador', () {
      final days = QuoteEventSnapshot(
        date: DateTime(2026, 11, 1),
        endDate: DateTime(2026, 11, 30),
      ).coveredCivilDates(maxDays: 3);

      expect(days, hasLength(3));
    });

    test('o resultado é imutável', () {
      final days = QuoteEventSnapshot(
        date: DateTime(2026, 11, 7),
      ).coveredCivilDates();

      expect(() => days.add(DateTime(2026, 11, 8)), throwsUnsupportedError);
    });
  });

  group('QuoteEventSnapshot.dayTimeFor', () {
    QuoteEventDayTime dayTime(
      DateTime date, {
      String? startTime,
      String? endTime,
    }) {
      return QuoteEventDayTime(
        date: date,
        startTime: startTime,
        endTime: endTime,
      );
    }

    test('devolve a linha do dia quando existe', () {
      final snapshot = QuoteEventSnapshot(
        date: DateTime(2026, 11, 7),
        endDate: DateTime(2026, 11, 8),
        dayTimes: [
          dayTime(DateTime(2026, 11, 8), startTime: '10:00', endTime: '16:00'),
        ],
      );

      final found = snapshot.dayTimeFor(DateTime(2026, 11, 8));

      expect(found?.startTime, '10:00');
      expect(found?.endTime, '16:00');
    });

    test('devolve null quando o dia não tem linha', () {
      final snapshot = QuoteEventSnapshot(
        date: DateTime(2026, 11, 7),
        dayTimes: [
          dayTime(DateTime(2026, 11, 8), startTime: '10:00'),
        ],
      );

      expect(snapshot.dayTimeFor(DateTime(2026, 11, 7)), isNull);
    });

    test('a comparação é CIVIL: a hora do argumento é irrelevante', () {
      final snapshot = QuoteEventSnapshot(
        date: DateTime(2026, 11, 7),
        dayTimes: [
          dayTime(DateTime(2026, 11, 7), startTime: '10:00'),
        ],
      );

      expect(
        snapshot.dayTimeFor(DateTime(2026, 11, 7, 23, 59))?.startTime,
        '10:00',
        reason:
            'a data vinda do banco e a derivada da faixa podem carregar '
            'horários diferentes e ainda assim serem o mesmo dia',
      );
    });

    test('não confunde dias de meses diferentes com o mesmo número', () {
      final snapshot = QuoteEventSnapshot(
        date: DateTime(2026, 10, 7),
        dayTimes: [
          dayTime(DateTime(2026, 10, 7), startTime: '10:00'),
        ],
      );

      expect(snapshot.dayTimeFor(DateTime(2026, 11, 7)), isNull);
    });
  });
}
