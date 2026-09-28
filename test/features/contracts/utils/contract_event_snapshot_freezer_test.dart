import 'package:eventpro/features/contracts/models/contract_event_snapshot.dart';
import 'package:eventpro/features/contracts/utils/contract_event_snapshot_freezer.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const freezer = ContractEventSnapshotFreezer();
  final frozenAt = DateTime(2026, 9, 22, 16, 30);

  group('ContractEventSnapshotFreezer', () {
    test('congela todos os dados do evento do orçamento', () {
      const event = QuoteEventSnapshot(
        name: '15 Anos',
        type: 'Baile de Debutantes',
        date: null,
        startTime: '19:00',
        endTime: '04:00',
        venueName: 'CAS Celebra',
        addressSummary: 'Av. Central, 100',
        guestCount: 200,
        honoreeName: 'Maria Vitória',
      );

      final snapshot = freezer.freeze(
        contractId: 'ctr-1',
        event: event,
        frozenAt: frozenAt,
      );

      expect(snapshot.contractId, 'ctr-1');
      expect(snapshot.name, '15 Anos');
      expect(snapshot.type, 'Baile de Debutantes');
      expect(snapshot.startTime, '19:00');
      expect(snapshot.endTime, '04:00');
      expect(snapshot.venueName, 'CAS Celebra');
      expect(snapshot.addressSummary, 'Av. Central, 100');
      expect(snapshot.guestCount, 200);
      expect(snapshot.honoreeName, 'Maria Vitória');
    });

    test('preserva a data do evento', () {
      final snapshot = freezer.freeze(
        contractId: 'ctr-1',
        event: QuoteEventSnapshot(date: DateTime(2026, 12, 19)),
        frozenAt: frozenAt,
      );

      expect(snapshot.date, DateTime(2026, 12, 19));
    });

    test('usa o instante informado como frozenAt', () {
      final snapshot = freezer.freeze(
        contractId: 'ctr-1',
        event: const QuoteEventSnapshot(name: 'Casamento'),
        frozenAt: frozenAt,
      );

      expect(snapshot.frozenAt, frozenAt);
    });

    test('evento sem homenageado congela honoreeName nulo', () {
      final snapshot = freezer.freeze(
        contractId: 'ctr-1',
        event: const QuoteEventSnapshot(name: 'Casamento'),
        frozenAt: frozenAt,
      );

      expect(snapshot.honoreeName, isNull);
    });

    test('orçamento sem dados de evento gera fotografia só com o contrato', () {
      final snapshot = freezer.freeze(
        contractId: 'ctr-1',
        event: QuoteEventSnapshot.empty,
        frozenAt: frozenAt,
      );

      expect(snapshot.contractId, 'ctr-1');
      expect(snapshot.name, isNull);
      expect(snapshot.type, isNull);
      expect(snapshot.date, isNull);
      expect(snapshot.startTime, isNull);
      expect(snapshot.endTime, isNull);
      expect(snapshot.venueName, isNull);
      expect(snapshot.addressSummary, isNull);
      expect(snapshot.guestCount, isNull);
      expect(snapshot.honoreeName, isNull);
      expect(snapshot.frozenAt, frozenAt);
    });

    test('o resultado é uma cópia: um novo orçamento não o alcança', () {
      const original = QuoteEventSnapshot(
        name: '15 Anos',
        honoreeName: 'Maria Vitória',
      );

      final frozen = freezer.freeze(
        contractId: 'ctr-1',
        event: original,
        frozenAt: frozenAt,
      );

      // Um orçamento "corrigido" depois do congelamento.
      final corrigido = original.copyWith(honoreeName: 'Maria Vitoria Silva');

      expect(corrigido.honoreeName, 'Maria Vitoria Silva');
      expect(
        frozen.honoreeName,
        'Maria Vitória',
        reason: 'a fotografia não acompanha o orçamento',
      );
      expect(frozen, isA<ContractEventSnapshot>());
    });
  });
}
