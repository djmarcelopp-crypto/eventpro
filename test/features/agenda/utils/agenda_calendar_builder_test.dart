import 'package:eventpro/features/agenda/models/agenda_month_day.dart';
import 'package:eventpro/features/agenda/models/agenda_occupancy.dart';
import 'package:eventpro/features/agenda/utils/agenda_calendar_builder.dart';
import 'package:flutter_test/flutter_test.dart';

AgendaOccupancy _occupancy({
  required String id,
  required DateTime start,
  required DateTime end,
  AgendaOccupancyKind kind = AgendaOccupancyKind.block,
}) {
  return AgendaOccupancy(id: id, kind: kind, title: id, start: start, end: end);
}

void main() {
  group('AgendaCalendarBuilder.buildForMonth', () {
    test('gera 42 células (6 semanas) para qualquer mês', () {
      final cells = AgendaCalendarBuilder.buildForMonth(
        reference: DateTime(2026, 8),
        occupancies: const [],
      );

      expect(cells.length, AgendaCalendarBuilder.gridSize);
      expect(cells.length, 42);
    });

    test('agosto de 2026 começa em sábado e dia 1 fica na 7ª coluna', () {
      // 01/08/2026 é sábado → offset 6 (sábado) considerando domingo=7.
      final cells = AgendaCalendarBuilder.buildForMonth(
        reference: DateTime(2026, 8),
        occupancies: const [],
      );

      final firstCell = cells.first.date;
      expect(firstCell.day, 26); // 26/07/2026 (domingo anterior)
      expect(firstCell.month, 7);
      // Dia 1 → índice 6
      expect(cells[6].date.day, 1);
      expect(cells[6].date.month, 8);
      expect(cells[6].isInMonth, isTrue);
    });

    test('marca como fora do mês as células de alinhamento', () {
      final cells = AgendaCalendarBuilder.buildForMonth(
        reference: DateTime(2026, 8),
        occupancies: const [],
      );

      expect(cells[0].isInMonth, isFalse);
      expect(cells[6].isInMonth, isTrue);
    });

    test('indexa ocupação pelo dia civil do início', () {
      final cells = AgendaCalendarBuilder.buildForMonth(
        reference: DateTime(2026, 8),
        occupancies: [
          _occupancy(
            id: 'oc1',
            start: DateTime(2026, 8, 10, 9, 0),
            end: DateTime(2026, 8, 10, 11, 0),
          ),
        ],
      );

      final day10 = cells.firstWhere((c) => c.date.day == 10 && c.isInMonth);
      expect(day10.occupancies.single.title, 'oc1');
    });

    test('ignora ocupações de outros meses', () {
      final cells = AgendaCalendarBuilder.buildForMonth(
        reference: DateTime(2026, 8),
        occupancies: [
          _occupancy(
            id: 'julho',
            start: DateTime(2026, 7, 10, 9, 0),
            end: DateTime(2026, 7, 10, 11, 0),
          ),
          _occupancy(
            id: 'setembro',
            start: DateTime(2026, 9, 10, 9, 0),
            end: DateTime(2026, 9, 10, 11, 0),
          ),
        ],
      );

      final daysWithEvents = cells.where(
        (c) => c.isInMonth && c.occupancies.isNotEmpty,
      );
      expect(daysWithEvents, isEmpty);
    });

    test('detecta conflito quando duas ocupações se sobrepõem', () {
      final cells = AgendaCalendarBuilder.buildForMonth(
        reference: DateTime(2026, 8),
        occupancies: [
          _occupancy(
            id: 'a',
            start: DateTime(2026, 8, 12, 9, 0),
            end: DateTime(2026, 8, 12, 12, 0),
          ),
          _occupancy(
            id: 'b',
            start: DateTime(2026, 8, 12, 10, 0),
            end: DateTime(2026, 8, 12, 14, 0),
          ),
        ],
      );

      final day12 = cells.firstWhere((c) => c.date.day == 12 && c.isInMonth);
      expect(day12.hasConflict, isTrue);
    });

    test('não detecta conflito quando ocupaões são sequenciais', () {
      final cells = AgendaCalendarBuilder.buildForMonth(
        reference: DateTime(2026, 8),
        occupancies: [
          _occupancy(
            id: 'a',
            start: DateTime(2026, 8, 12, 9, 0),
            end: DateTime(2026, 8, 12, 10, 0),
          ),
          _occupancy(
            id: 'b',
            start: DateTime(2026, 8, 12, 10, 0),
            end: DateTime(2026, 8, 12, 11, 0),
          ),
        ],
      );

      final day12 = cells.firstWhere((c) => c.date.day == 12 && c.isInMonth);
      expect(day12.hasConflict, isFalse);
      expect(day12.occupancies.length, 2);
    });

    test('suporta primeira-feira da semana (segunda-feira = 1)', () {
      // 01/08/2026 é sábado → offset 5 (sábado) considerando segunda=1.
      final cells = AgendaCalendarBuilder.buildForMonth(
        reference: DateTime(2026, 8),
        occupancies: const [],
        firstDayOfWeek: DateTime.monday,
      );

      // Dia 1 deve estar na 6ª coluna (índice 5).
      final dayOne = cells.indexWhere(
        (c) => c.date.day == 1 && c.date.month == 8,
      );
      expect(dayOne, 5);
    });

    // CP-2 — a grade mensal indexa por TODO dia abrangido pelo intervalo, e não
    // só pelo dia de início. É a MESMA regra semiaberta do painel do dia
    // (`start < dayEnd && end > dayStart`), então as duas visões concordam.
    //
    // Antes, um evento de 07 a 09/11 aparecia apenas no dia 07 na grade,
    // enquanto o painel do dia já o mostrava nos três — a inconsistência que
    // estes testes travam.
    group('multi-dia e virada de noite', () {
      List<AgendaMonthDay> november(List<AgendaOccupancy> occupancies) {
        return AgendaCalendarBuilder.buildForMonth(
          reference: DateTime(2026, 11),
          occupancies: occupancies,
        );
      }

      AgendaMonthDay dayOf(List<AgendaMonthDay> cells, int day) =>
          cells.firstWhere((c) => c.date.day == day && c.isInMonth);

      List<String> idsOn(List<AgendaMonthDay> cells, int day) =>
          dayOf(cells, day).occupancies.map((o) => o.id).toList();

      test('evento de dois dias aparece nos DOIS dias', () {
        final cells = november([
          _occupancy(
            id: 'multi',
            start: DateTime(2026, 11, 7, 10),
            end: DateTime(2026, 11, 8, 16),
          ),
        ]);

        expect(idsOn(cells, 7), ['multi']);
        expect(
          idsOn(cells, 8),
          ['multi'],
          reason: 'o dia 08 está abrangido pelo intervalo e precisa constar',
        );
      });

      test('evento de três dias aparece nos TRÊS dias', () {
        final cells = november([
          _occupancy(
            id: 'festival',
            start: DateTime(2026, 11, 7, 10),
            end: DateTime(2026, 11, 9, 16),
          ),
        ]);

        expect(idsOn(cells, 7), ['festival']);
        expect(idsOn(cells, 8), ['festival']);
        expect(idsOn(cells, 9), ['festival']);
      });

      test('não vaza para o dia seguinte ao término', () {
        final cells = november([
          _occupancy(
            id: 'multi',
            start: DateTime(2026, 11, 7, 10),
            end: DateTime(2026, 11, 8, 16),
          ),
        ]);

        expect(dayOf(cells, 9).occupancies, isEmpty);
        expect(dayOf(cells, 6).occupancies, isEmpty);
      });

      test('virada de noite ocupa os dois dias civis', () {
        final cells = november([
          _occupancy(
            id: 'madrugada',
            start: DateTime(2026, 11, 20, 22),
            end: DateTime(2026, 11, 21, 2),
          ),
        ]);

        expect(idsOn(cells, 20), ['madrugada']);
        expect(
          idsOn(cells, 21),
          ['madrugada'],
          reason:
              'o compromisso atravessa a meia-noite: o dia 21 é abrangido, '
              'exatamente como o painel do dia já mostrava',
        );
      });

      test('término exatamente à meia-noite NÃO marca o dia seguinte', () {
        final cells = november([
          _occupancy(
            id: 'ate-meia-noite',
            start: DateTime(2026, 11, 20, 20),
            end: DateTime(2026, 11, 21),
          ),
        ]);

        expect(idsOn(cells, 20), ['ate-meia-noite']);
        expect(
          dayOf(cells, 21).occupancies,
          isEmpty,
          reason:
              'intervalo semiaberto: o fim pertence ao dia 21 mas o dia 21 não '
              'é ocupado — mesma borda do painel do dia',
        );
      });

      test('evento multi-dia não conflita consigo mesmo no dia do meio', () {
        final cells = november([
          _occupancy(
            id: 'festival',
            start: DateTime(2026, 11, 7, 10),
            end: DateTime(2026, 11, 9, 16),
          ),
        ]);

        expect(
          dayOf(cells, 8).hasConflict,
          isFalse,
          reason: 'o dia do meio tem UM compromisso, não dois',
        );
      });

      test('conflito é detectado no dia do meio com outro compromisso', () {
        final cells = november([
          _occupancy(
            id: 'festival',
            start: DateTime(2026, 11, 7, 10),
            end: DateTime(2026, 11, 9, 16),
          ),
          _occupancy(
            id: 'avulso',
            start: DateTime(2026, 11, 8, 9),
            end: DateTime(2026, 11, 8, 12),
          ),
        ]);

        expect(
          dayOf(cells, 8).hasConflict,
          isTrue,
          reason:
              'a grade passa a concordar com os resolvers: há sobreposição no '
              'dia 08',
        );
        expect(dayOf(cells, 8).occupancies, hasLength(2));
      });

      test('evento que começa no mês anterior aparece nos dias do mês', () {
        final cells = november([
          _occupancy(
            id: 'transbordo',
            start: DateTime(2026, 10, 30, 10),
            end: DateTime(2026, 11, 2, 16),
          ),
        ]);

        expect(idsOn(cells, 1), ['transbordo']);
        expect(idsOn(cells, 2), ['transbordo']);
      });

      // CP-3 (v36) — evento POR DIA.
      //
      // Antes da v36 um evento multi-dia sempre chegava à grade como UMA
      // ocupação que atravessava a faixa. Com horários por dia ele passa a
      // chegar como várias, uma por dia. A grade não muda em nada: continua
      // indexando cada ocupação pelo dia civil que ela abrange — e é isso que
      // estes testes travam, porque a mudança aconteceu no produtor das
      // ocupações, não aqui.
      test('evento por dia aparece nos DOIS dias, como ocupações distintas', () {
        final cells = november([
          _occupancy(
            id: 'congresso#2026-11-07',
            start: DateTime(2026, 11, 7, 10),
            end: DateTime(2026, 11, 7, 16),
          ),
          _occupancy(
            id: 'congresso#2026-11-08',
            start: DateTime(2026, 11, 8, 9),
            end: DateTime(2026, 11, 8, 12),
          ),
        ]);

        expect(idsOn(cells, 7), ['congresso#2026-11-07']);
        expect(idsOn(cells, 8), ['congresso#2026-11-08']);
      });

      test('as ocupações diárias NÃO são lidas como conflito entre si', () {
        final cells = november([
          _occupancy(
            id: 'congresso#2026-11-07',
            start: DateTime(2026, 11, 7, 10),
            end: DateTime(2026, 11, 7, 16),
          ),
          _occupancy(
            id: 'congresso#2026-11-08',
            start: DateTime(2026, 11, 8, 9),
            end: DateTime(2026, 11, 8, 12),
          ),
        ]);

        expect(
          dayOf(cells, 7).hasConflict,
          isFalse,
          reason: 'cada dia tem UM compromisso: o mesmo evento, em outro dia',
        );
        expect(dayOf(cells, 8).hasConflict, isFalse);
      });

      test('o intervalo livre entre os dias não fica ocupado na grade', () {
        final cells = november([
          _occupancy(
            id: 'congresso#2026-11-07',
            start: DateTime(2026, 11, 7, 10),
            end: DateTime(2026, 11, 7, 16),
          ),
          _occupancy(
            id: 'congresso#2026-11-08',
            start: DateTime(2026, 11, 8, 9),
            end: DateTime(2026, 11, 8, 12),
          ),
        ]);

        expect(dayOf(cells, 6).occupancies, isEmpty);
        expect(
          dayOf(cells, 7).occupancies.single.end,
          DateTime(2026, 11, 7, 16),
          reason:
              'a ocupação do dia 07 termina no dia 07 e não transborda para o '
              'dia 08, como faria um bloco contínuo',
        );
        expect(dayOf(cells, 9).occupancies, isEmpty);
      });

      test('ainda há conflito real quando um terceiro cai numa janela', () {
        final cells = november([
          _occupancy(
            id: 'congresso#2026-11-08',
            start: DateTime(2026, 11, 8, 9),
            end: DateTime(2026, 11, 8, 12),
          ),
          _occupancy(
            id: 'avulso',
            start: DateTime(2026, 11, 8, 10),
            end: DateTime(2026, 11, 8, 14),
          ),
        ]);

        expect(dayOf(cells, 8).hasConflict, isTrue);
        expect(dayOf(cells, 8).occupancies, hasLength(2));
      });
    });
  });

  group('AgendaCalendarBuilder — fonte ÚNICA da semana (§1 Ajuste Premium)', () {
    test('rótulos oficiais começam no DOMINGO e terminam no SÁBADO', () {
      expect(AgendaCalendarBuilder.weekDayLabels, [
        'Dom',
        'Seg',
        'Ter',
        'Qua',
        'Qui',
        'Sex',
        'Sáb',
      ]);
      expect(AgendaCalendarBuilder.weekDayLabels.first, 'Dom');
      expect(AgendaCalendarBuilder.weekDayLabels.last, 'Sáb');
      expect(AgendaCalendarBuilder.weekStartDay, DateTime.sunday);
    });

    test('rótulos longos seguem a MESMA ordem (índice 0 = Domingo)', () {
      expect(AgendaCalendarBuilder.weekDayLongLabels.length, 7);
      expect(AgendaCalendarBuilder.weekDayLongLabels.first, 'Domingo');
      expect(AgendaCalendarBuilder.weekDayLongLabels.last, 'Sábado');
    });

    test('weekColumnOf: domingo=0, segunda=1, ..., sábado=6', () {
      expect(AgendaCalendarBuilder.weekColumnOf(DateTime(2026, 8, 2)), 0);
      expect(AgendaCalendarBuilder.weekColumnOf(DateTime(2026, 8, 3)), 1);
      expect(AgendaCalendarBuilder.weekColumnOf(DateTime(2026, 8, 8)), 6);
    });

    test('gridStartFor: agosto/2026 começa no DOMINGO 26/07/2026', () {
      final gridStart = AgendaCalendarBuilder.gridStartFor(DateTime(2026, 8));
      expect(gridStart, DateTime(2026, 7, 26));
      expect(gridStart.weekday, DateTime.sunday);
    });

    test('gridLengthFor: múltiplo de 7 que cobre o mês inteiro', () {
      expect(AgendaCalendarBuilder.gridLengthFor(DateTime(2026, 8)), 42);
      // fev/2026 começa num domingo e tem 28 dias → 4 semanas exatas.
      expect(AgendaCalendarBuilder.gridLengthFor(DateTime(2026, 2)), 28);
      expect(AgendaCalendarBuilder.gridLengthFor(DateTime(2026, 2)) % 7, 0);
    });
  });
}
