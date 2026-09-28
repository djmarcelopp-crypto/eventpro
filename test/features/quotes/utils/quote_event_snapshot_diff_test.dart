import 'package:flutter_test/flutter_test.dart';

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
  });
}
