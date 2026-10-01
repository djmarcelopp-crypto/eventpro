import 'package:eventpro/core/utils/civil_day_range.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CivilDayRange.endCivilDate', () {
    test('sem início não há término', () {
      expect(CivilDayRange.endCivilDate(start: null), isNull);
      expect(
        CivilDayRange.endCivilDate(start: null, end: DateTime(2026, 11, 9)),
        isNull,
      );
    });

    test('sem término, termina no próprio dia inicial', () {
      expect(
        CivilDayRange.endCivilDate(start: DateTime(2026, 11, 7)),
        DateTime(2026, 11, 7),
      );
    });

    test('normaliza a hora do início para meia-noite civil', () {
      expect(
        CivilDayRange.endCivilDate(start: DateTime(2026, 11, 7, 23, 45)),
        DateTime(2026, 11, 7),
      );
    });

    test('faixa invertida é tratada como evento de um dia', () {
      expect(
        CivilDayRange.endCivilDate(
          start: DateTime(2026, 11, 9),
          end: DateTime(2026, 11, 7),
        ),
        DateTime(2026, 11, 9),
        reason:
            'um dado invertido não pode derivar um término no passado — o '
            'conservador é tratá-lo como um dia só',
      );
    });

    test('término igual ao início continua um dia', () {
      expect(
        CivilDayRange.endCivilDate(
          start: DateTime(2026, 11, 7),
          end: DateTime(2026, 11, 7),
        ),
        DateTime(2026, 11, 7),
      );
    });
  });

  group('CivilDayRange.between', () {
    test('sem início devolve vazio', () {
      expect(CivilDayRange.between(start: null), isEmpty);
      expect(
        CivilDayRange.between(start: null, end: DateTime(2026, 11, 9)),
        isEmpty,
      );
    });

    test('um dia devolve exatamente o seu dia', () {
      expect(CivilDayRange.between(start: DateTime(2026, 11, 7)), [
        DateTime(2026, 11, 7),
      ]);
    });

    test('multi-dia é INCLUSIVO nas duas pontas', () {
      expect(
        CivilDayRange.between(
          start: DateTime(2026, 11, 7),
          end: DateTime(2026, 11, 10),
        ),
        [
          DateTime(2026, 11, 7),
          DateTime(2026, 11, 8),
          DateTime(2026, 11, 9),
          DateTime(2026, 11, 10),
        ],
      );
    });

    test('a hora de cada ponta é irrelevante', () {
      expect(
        CivilDayRange.between(
          start: DateTime(2026, 11, 7, 23, 59),
          end: DateTime(2026, 11, 8, 0, 1),
        ),
        [DateTime(2026, 11, 7), DateTime(2026, 11, 8)],
      );
    });

    test('atravessa a virada de mês e de ano', () {
      expect(
        CivilDayRange.between(
          start: DateTime(2026, 12, 31),
          end: DateTime(2027, 1, 2),
        ),
        [DateTime(2026, 12, 31), DateTime(2027, 1, 1), DateTime(2027, 1, 2)],
      );
    });

    test('faixa invertida devolve um dia só, nunca vazio', () {
      expect(
        CivilDayRange.between(
          start: DateTime(2026, 11, 9),
          end: DateTime(2026, 11, 7),
        ),
        [DateTime(2026, 11, 9)],
      );
    });

    test('o teto corta a faixa absurda a partir do INÍCIO', () {
      final days = CivilDayRange.between(
        start: DateTime(2026, 1, 1),
        // Um ano digitado errado: 9999 em vez de 2026.
        end: DateTime(9999, 1, 1),
        maxDays: 10,
      );

      expect(days, hasLength(10));
      expect(
        days.first,
        DateTime(2026, 1, 1),
        reason:
            'se a faixa for absurda, os primeiros dias continuam corretos em '
            'vez de a leitura travar',
      );
      expect(days.last, DateTime(2026, 1, 10));
    });

    test('o teto padrão é o de CivilDayRange', () {
      final days = CivilDayRange.between(
        start: DateTime(2026, 1, 1),
        end: DateTime(9999, 1, 1),
      );

      expect(days, hasLength(CivilDayRange.maxDays));
    });

    test('a lista devolvida não aceita escrita', () {
      final days = CivilDayRange.between(start: DateTime(2026, 11, 7));

      expect(() => days.add(DateTime(2026, 11, 8)), throwsUnsupportedError);
    });
  });
}
