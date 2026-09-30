import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/quotes/models/event_day_times_mode.dart';
import 'package:eventpro/features/quotes/models/quote_event_day_time.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/utils/quote_event_snapshot_diff.dart';

void main() {
  group('QuoteEventSnapshotDiff', () {
    test('snapshots idênticos não produzem alteração', () {
      const snapshot = QuoteEventSnapshot(
        name: 'Festa',
        type: 'Social',
        startTime: '18:00',
        endTime: '23:00',
        venueName: 'Salão',
        addressSummary: 'Rua A, 1',
        guestCount: 100,
        honoreeName: 'Ana',
      );

      expect(
        QuoteEventSnapshotDiff.compare(current: snapshot, proposed: snapshot),
        isEmpty,
      );
    });

    test('detecta cada campo alterado com before e after serializados', () {
      final current = QuoteEventSnapshot(
        name: 'Antigo',
        guestCount: 100,
        date: DateTime(2026, 9, 15),
      );
      final proposed = QuoteEventSnapshot(
        name: 'Novo',
        guestCount: 250,
        date: DateTime(2026, 9, 16),
      );

      final changes = QuoteEventSnapshotDiff.compare(
        current: current,
        proposed: proposed,
      );

      expect(
        {
          for (final change in changes)
            change.fieldName: (change.beforeValue, change.afterValue),
        },
        {
          'name': ('Antigo', 'Novo'),
          'date': ('2026-09-15', '2026-09-16'),
          'guestCount': ('100', '250'),
        },
      );
    });

    test('ordem dos campos é canônica e estável', () {
      final current = QuoteEventSnapshot(
        name: 'n1',
        type: 't1',
        date: DateTime(2026, 1, 1),
        startTime: '18:00',
        endTime: '22:00',
        venueName: 'v1',
        addressSummary: 'a1',
        guestCount: 1,
        honoreeName: 'h1',
      );
      final proposed = QuoteEventSnapshot(
        name: 'n2',
        type: 't2',
        date: DateTime(2026, 1, 2),
        startTime: '19:00',
        endTime: '23:00',
        venueName: 'v2',
        addressSummary: 'a2',
        guestCount: 2,
        honoreeName: 'h2',
      );

      expect(
        QuoteEventSnapshotDiff.compare(current: current, proposed: proposed)
            .map((change) => change.fieldName),
        [
          'name',
          'type',
          'date',
          'startTime',
          'endTime',
          'venueName',
          'addressSummary',
          'guestCount',
          'honoreeName',
        ],
      );
    });

    test('string vazia e espaços normalizam para ausência de valor', () {
      const current = QuoteEventSnapshot(honoreeName: 'Ana');
      const proposed = QuoteEventSnapshot(honoreeName: '   ');

      final changes = QuoteEventSnapshotDiff.compare(
        current: current,
        proposed: proposed,
      );

      expect(changes.single.fieldName, 'honoreeName');
      expect(changes.single.beforeValue, 'Ana');
      expect(changes.single.afterValue, isNull);
    });

    test('valores com espaços nas bordas comparam sem ruído', () {
      const current = QuoteEventSnapshot(venueName: 'Salão Principal');
      const proposed = QuoteEventSnapshot(venueName: '  Salão Principal  ');

      expect(
        QuoteEventSnapshotDiff.compare(
          current: current,
          proposed: proposed,
        ),
        isEmpty,
      );
    });

    test('data e hora do dia não afetam a comparação de data', () {
      final current = QuoteEventSnapshot(date: DateTime(2026, 9, 15, 8, 30));
      final proposed = QuoteEventSnapshot(date: DateTime(2026, 9, 15, 22, 45));

      expect(
        QuoteEventSnapshotDiff.compare(
          current: current,
          proposed: proposed,
        ),
        isEmpty,
      );
    });

    test('campo preenchido em snapshot vazio gera diff', () {
      final changes = QuoteEventSnapshotDiff.compare(
        current: QuoteEventSnapshot.empty,
        proposed: const QuoteEventSnapshot(honoreeName: 'Ana'),
      );

      expect(changes.single.fieldName, 'honoreeName');
      expect(changes.single.beforeValue, isNull);
      expect(changes.single.afterValue, 'Ana');
    });

    // CP-3.3 (v36) — horários por dia.
    //
    // O campo precisa ser DETECTADO para que o serviço de revisão o recuse como
    // temporal. Sem entrada aqui, uma diferença nesse campo cairia na rede de
    // segurança e seria reportada como bloqueio comercial — mensagem errada para
    // um dado de agenda.
    group('horários por dia', () {
      QuoteEventDayTime row(DateTime date, {String? start, String? end}) {
        return QuoteEventDayTime(date: date, startTime: start, endTime: end);
      }

      test('snapshots sem linhas não produzem diff', () {
        final current = QuoteEventSnapshot(
          dayTimesMode: EventDayTimesMode.perDay,
          date: DateTime(2026, 11, 7),
        );

        expect(
          QuoteEventSnapshotDiff.compare(
            current: current,
            proposed: current.copyWith(dayTimesMode: EventDayTimesMode.perDay),
          ),
          isEmpty,
        );
      });

      test('adicionar um dia com horário próprio gera diff temporal', () {
        final changes = QuoteEventSnapshotDiff.compare(
          current: QuoteEventSnapshot(date: DateTime(2026, 11, 7)),
          proposed: QuoteEventSnapshot(
            date: DateTime(2026, 11, 7),
            dayTimesMode: EventDayTimesMode.perDay,
            dayTimes: [row(DateTime(2026, 11, 8), start: '10:00', end: '16:00')],
          ),
        );

        expect(changes.single.fieldName, 'dayTimes');
        expect(changes.single.beforeValue, isNull);
        expect(
          changes.single.afterValue,
          '2026-11-08 10:00-16:00',
        );
      });

      test('a comparação ignora a ORDEM das linhas', () {
        final day7 = row(DateTime(2026, 11, 7), start: '09:00', end: '18:00');
        final day8 = row(DateTime(2026, 11, 8), start: '10:00', end: '16:00');

        final current = QuoteEventSnapshot(
          dayTimesMode: EventDayTimesMode.perDay,
          dayTimes: [day7, day8],
        );
        final proposed = QuoteEventSnapshot(
          dayTimesMode: EventDayTimesMode.perDay,
          dayTimes: [day8, day7],
        );

        expect(
          QuoteEventSnapshotDiff.compare(
            current: current,
            proposed: proposed,
          ),
          isEmpty,
          reason:
              'a leitura pode devolver as linhas em ordem diferente; isso não '
              'é uma alteração do evento e não pode virar registro de revisão',
        );
      });

      test('horário HERDADO é serializado como ausência, sem ruído', () {
        final withInheritedEnd = QuoteEventSnapshot(
          dayTimesMode: EventDayTimesMode.perDay,
          dayTimes: [row(DateTime(2026, 11, 8), start: '10:00')],
        );

        expect(
          QuoteEventSnapshotDiff.compare(
            current: withInheritedEnd,
            proposed: withInheritedEnd.copyWith(
              dayTimes: [row(DateTime(2026, 11, 8), start: '10:00')],
            ),
          ),
          isEmpty,
        );
      });

      test('o campo entra na ordem canônica logo após os horários globais', () {
        final current = QuoteEventSnapshot(
          date: DateTime(2026, 11, 7),
          startTime: '09:00',
          endTime: '18:00',
        );
        final proposed = QuoteEventSnapshot(
          date: DateTime(2026, 11, 7),
          startTime: '08:00',
          endTime: '17:00',
          dayTimesMode: EventDayTimesMode.perDay,
          dayTimes: [row(DateTime(2026, 11, 8), start: '10:00')],
        );

        expect(
          QuoteEventSnapshotDiff.compare(current: current, proposed: proposed)
              .map((change) => change.fieldName),
          ['startTime', 'endTime', 'dayTimes'],
        );
      });
    });
  });
}
