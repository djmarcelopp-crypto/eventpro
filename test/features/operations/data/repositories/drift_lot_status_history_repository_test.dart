import 'dart:io';

import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/operations/data/repositories/drift_lot_status_history_repository.dart';
import 'package:eventpro/features/operations/models/lot_status_history_entry.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../operations_database_helpers.dart';

void main() {
  group('DriftLotStatusHistoryRepository', () {
    late Directory tempDir;
    late File dbFile;
    late AppDatabase database;
    late DriftLotStatusHistoryRepository repository;

    final stamp = DateTime(2026, 7, 1, 9);

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'lot_status_history_repo_test_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
      database = AppDatabase.forTesting(dbFile);
      repository = DriftLotStatusHistoryRepository(database);
      await seedOperationalParents(database);
      await seedOperationalLot(database);
    });

    tearDown(() async {
      await database.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('insert e listByLotId ordenado por changedAt', () async {
      await repository.insert(
        LotStatusHistoryEntry(
          id: 'h-1',
          lotId: 'lot-1',
          fromStatus: OperationalLotStatus.planned,
          toStatus: OperationalLotStatus.preparing,
          changedAt: DateTime(2026, 3, 14, 8),
          responsibleTeamMemberId: 'member-1',
          observation: 'iniciando separação',
          createdAt: stamp,
        ),
      );
      await repository.insert(
        LotStatusHistoryEntry(
          id: 'h-2',
          lotId: 'lot-1',
          fromStatus: OperationalLotStatus.preparing,
          toStatus: OperationalLotStatus.ready,
          changedAt: DateTime(2026, 3, 14, 10),
          createdAt: stamp,
        ),
      );

      final entries = await repository.listByLotId('lot-1');
      expect(entries, hasLength(2));
      expect(entries.first.toStatus, OperationalLotStatus.preparing);
      expect(entries.last.toStatus, OperationalLotStatus.ready);

      final persisted = await repository.findById('h-1');
      expect(persisted?.fromStatus, OperationalLotStatus.planned);
      expect(persisted?.toStatus, OperationalLotStatus.preparing);
      expect(persisted?.changedAt, DateTime(2026, 3, 14, 8));
      expect(persisted?.responsibleTeamMemberId, 'member-1');
      expect(persisted?.observation, 'iniciando separação');
    });

    test('transição para finalized persiste corretamente', () async {
      await repository.insert(
        LotStatusHistoryEntry(
          id: 'h-1',
          lotId: 'lot-1',
          fromStatus: OperationalLotStatus.review,
          toStatus: OperationalLotStatus.finalized,
          changedAt: DateTime(2026, 3, 14, 12),
          createdAt: stamp,
        ),
      );

      final persisted = await repository.findById('h-1');
      expect(persisted?.fromStatus, OperationalLotStatus.review);
      expect(persisted?.toStatus, OperationalLotStatus.finalized);
    });

    test('FK set null limpa responsável quando o membro é apagado', () async {
      await repository.insert(
        LotStatusHistoryEntry(
          id: 'h-1',
          lotId: 'lot-1',
          fromStatus: OperationalLotStatus.planned,
          toStatus: OperationalLotStatus.preparing,
          changedAt: DateTime(2026, 3, 14, 8),
          responsibleTeamMemberId: 'member-1',
          createdAt: stamp,
        ),
      );

      await (database.delete(
        database.teamMembers,
      )..where((row) => row.id.equals('member-1'))).go();

      final persisted = await repository.findById('h-1');
      expect(persisted?.responsibleTeamMemberId, isNull);
      expect(persisted?.toStatus, OperationalLotStatus.preparing);
    });

    test('FK cascade apaga histórico quando o lote é apagado', () async {
      await repository.insert(
        LotStatusHistoryEntry(
          id: 'h-1',
          lotId: 'lot-1',
          fromStatus: OperationalLotStatus.planned,
          toStatus: OperationalLotStatus.preparing,
          changedAt: DateTime(2026, 3, 14, 8),
          createdAt: stamp,
        ),
      );

      await (database.delete(
        database.operationalLots,
      )..where((row) => row.id.equals('lot-1'))).go();

      expect(await repository.listByLotId('lot-1'), isEmpty);
    });
  });
}
