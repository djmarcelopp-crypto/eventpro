import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/contracts/data/mappers/contract_event_snapshot_mapper.dart';
import 'package:eventpro/features/contracts/models/contract_event_snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final frozenAt = DateTime(2026, 9, 22, 12, 39, 33);

  group('ContractEventSnapshotMapper', () {
    test('toDomain maps every field, including honoreeName', () {
      final row = ContractEventSnapshotRow(
        contractId: 'ctr-1',
        name: '15 Anos',
        type: 'Baile de Debutantes',
        eventDate: '2026-12-19',
        startTime: '19:00',
        endTime: '04:00',
        venueName: 'CAS Celebra',
        addressSummary: 'Av. Central, 100',
        guestCount: 200,
        honoreeName: 'Maria Vitória',
        frozenAt: frozenAt.millisecondsSinceEpoch,
      );

      final snapshot = ContractEventSnapshotMapper.toDomain(row);

      expect(snapshot.contractId, 'ctr-1');
      expect(snapshot.name, '15 Anos');
      expect(snapshot.type, 'Baile de Debutantes');
      expect(snapshot.date, DateTime(2026, 12, 19));
      expect(snapshot.startTime, '19:00');
      expect(snapshot.endTime, '04:00');
      expect(snapshot.venueName, 'CAS Celebra');
      expect(snapshot.addressSummary, 'Av. Central, 100');
      expect(snapshot.guestCount, 200);
      expect(snapshot.honoreeName, 'Maria Vitória');
      expect(snapshot.frozenAt, frozenAt);
    });

    test('toDomain keeps absent optional fields as null', () {
      final row = ContractEventSnapshotRow(
        contractId: 'ctr-1',
        name: null,
        type: null,
        eventDate: null,
        startTime: null,
        endTime: null,
        venueName: null,
        addressSummary: null,
        guestCount: null,
        honoreeName: null,
        frozenAt: frozenAt.millisecondsSinceEpoch,
      );

      final snapshot = ContractEventSnapshotMapper.toDomain(row);

      expect(snapshot.name, isNull);
      expect(snapshot.date, isNull);
      expect(snapshot.guestCount, isNull);
      expect(snapshot.honoreeName, isNull);
      expect(snapshot.frozenAt, frozenAt);
    });

    test('toInsertCompanion maps every field and serializes the date as ISO',
        () {
      final snapshot = ContractEventSnapshot(
        contractId: 'ctr-1',
        name: '15 Anos',
        type: 'Baile de Debutantes',
        date: DateTime(2026, 12, 19),
        startTime: '19:00',
        endTime: '04:00',
        venueName: 'CAS Celebra',
        addressSummary: 'Av. Central, 100',
        guestCount: 200,
        honoreeName: 'Maria Vitória',
        frozenAt: frozenAt,
      );

      final companion = ContractEventSnapshotMapper.toInsertCompanion(
        snapshot,
      );

      expect(companion.contractId.value, 'ctr-1');
      expect(companion.name.value, '15 Anos');
      expect(companion.type.value, 'Baile de Debutantes');
      expect(companion.eventDate.value, '2026-12-19');
      expect(companion.startTime.value, '19:00');
      expect(companion.endTime.value, '04:00');
      expect(companion.venueName.value, 'CAS Celebra');
      expect(companion.addressSummary.value, 'Av. Central, 100');
      expect(companion.guestCount.value, 200);
      expect(companion.honoreeName.value, 'Maria Vitória');
      expect(companion.frozenAt.value, frozenAt.millisecondsSinceEpoch);
    });

    test('domain -> companion -> domain round-trips the snapshot', () {
      final original = ContractEventSnapshot(
        contractId: 'ctr-1',
        name: '15 Anos',
        date: DateTime(2026, 12, 19),
        guestCount: 200,
        honoreeName: 'Maria Vitória',
        frozenAt: frozenAt,
      );

      final companion = ContractEventSnapshotMapper.toInsertCompanion(
        original,
      );
      final row = ContractEventSnapshotRow(
        contractId: companion.contractId.value,
        name: companion.name.value,
        type: companion.type.value,
        eventDate: companion.eventDate.value,
        startTime: companion.startTime.value,
        endTime: companion.endTime.value,
        venueName: companion.venueName.value,
        addressSummary: companion.addressSummary.value,
        guestCount: companion.guestCount.value,
        honoreeName: companion.honoreeName.value,
        frozenAt: companion.frozenAt.value,
      );

      expect(ContractEventSnapshotMapper.toDomain(row), original);
    });
  });
}
