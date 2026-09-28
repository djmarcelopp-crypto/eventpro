import 'dart:io';

import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/contracts/data/repositories/drift_contract_event_snapshot_repository.dart';
import 'package:eventpro/features/contracts/data/repositories/drift_contract_repository.dart';
import 'package:eventpro/features/contracts/models/contract.dart';
import 'package:eventpro/features/contracts/models/contract_event_snapshot.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DriftContractEventSnapshotRepository (schema v33)', () {
    late Directory tempDir;
    late File dbFile;
    late AppDatabase database;
    late DriftContractRepository contractRepository;
    late DriftContractEventSnapshotRepository snapshotRepository;
    final now = DateTime(2026, 9, 22, 12, 39, 33);

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('contract_event_snap_');
      dbFile = File('${tempDir.path}/eventpro.sqlite');
      database = AppDatabase.forTesting(dbFile);
      contractRepository = DriftContractRepository(database);
      snapshotRepository = DriftContractEventSnapshotRepository(database);

      await database
          .into(database.quotes)
          .insert(
            QuotesCompanion.insert(
              id: 'quote-1',
              number: 'ORC-1',
              status: 'approved',
              subtotalCents: 0,
              discountCents: 0,
              freightCents: 0,
              totalCents: 0,
              createdAt: 1_700_000_000_000,
              updatedAt: 1_700_000_000_000,
            ),
          );
      await contractRepository.insert(
        Contract(
          id: 'ctr-1',
          quoteId: 'quote-1',
          contractNumber: 'CTR-1',
          status: ContractStatus.generated,
          createdAt: now,
          updatedAt: now,
        ),
      );
    });

    tearDown(() async {
      await database.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('findByContractId returns null when the contract has no snapshot',
        () async {
      expect(await snapshotRepository.findByContractId('ctr-1'), isNull);
    });

    test('insert persists every field and findByContractId reads it back',
        () async {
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
        frozenAt: now,
      );

      await snapshotRepository.insert(snapshot);

      expect(await snapshotRepository.findByContractId('ctr-1'), snapshot);
    });

    test('insert persists a snapshot whose optional fields are null',
        () async {
      final snapshot = ContractEventSnapshot(contractId: 'ctr-1', frozenAt: now);

      await snapshotRepository.insert(snapshot);

      final loaded = await snapshotRepository.findByContractId('ctr-1');
      expect(loaded, isNotNull);
      expect(loaded!.name, isNull);
      expect(loaded.date, isNull);
      expect(loaded.guestCount, isNull);
      expect(loaded.honoreeName, isNull);
      expect(loaded.frozenAt, now);
    });

    test('the snapshot is 1:1: inserting twice for the same contract fails',
        () async {
      final snapshot = ContractEventSnapshot(
        contractId: 'ctr-1',
        honoreeName: 'Maria Vitória',
        frozenAt: now,
      );
      await snapshotRepository.insert(snapshot);

      expect(
        () => snapshotRepository.insert(snapshot),
        throwsA(isA<Exception>()),
        reason: 'contract_id é a chave primária — 1:1 com o contrato',
      );
    });

    test('deleting the contract cascades to its event snapshot', () async {
      await snapshotRepository.insert(
        ContractEventSnapshot(
          contractId: 'ctr-1',
          honoreeName: 'Maria Vitória',
          frozenAt: now,
        ),
      );

      await contractRepository.delete('ctr-1');

      expect(
        await snapshotRepository.findByContractId('ctr-1'),
        isNull,
        reason: 'o snapshot não sobrevive ao contrato (onDelete: cascade)',
      );
    });
  });
}
