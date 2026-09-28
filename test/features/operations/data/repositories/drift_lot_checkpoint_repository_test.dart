import 'dart:io';

import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/operations/data/repositories/drift_lot_checkpoint_repository.dart';
import 'package:eventpro/features/operations/models/lot_checkpoint.dart';
import 'package:eventpro/features/operations/models/lot_checkpoint_status.dart';
import 'package:eventpro/features/operations/models/lot_checkpoint_type.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../operations_database_helpers.dart';

void main() {
  group('DriftLotCheckpointRepository', () {
    late Directory tempDir;
    late File dbFile;
    late AppDatabase database;
    late DriftLotCheckpointRepository repository;

    final stamp = DateTime(2026, 7, 1, 9);

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'lot_checkpoint_repo_test_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
      database = AppDatabase.forTesting(dbFile);
      repository = DriftLotCheckpointRepository(database);
      await seedOperationalParents(database);
      await seedOperationalLot(database);
    });

    tearDown(() async {
      await database.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('CRUD e listByLotId ordenado por occurredAt', () async {
      final separation = LotCheckpoint(
        id: 'cp-sep',
        lotId: 'lot-1',
        type: LotCheckpointType.separation,
        status: LotCheckpointStatus.completed,
        occurredAt: DateTime(2026, 3, 14, 8),
        responsibleTeamMemberId: 'member-1',
        observation: 'material separado',
        quantityChecked: 4,
        createdAt: stamp,
      );
      final conference = LotCheckpoint(
        id: 'cp-conf',
        lotId: 'lot-1',
        type: LotCheckpointType.conference,
        status: LotCheckpointStatus.completed,
        occurredAt: DateTime(2026, 3, 14, 9),
        createdAt: stamp,
      );

      await repository.insert(conference);
      await repository.insert(separation);

      final checkpoints = await repository.listByLotId('lot-1');
      expect(checkpoints, hasLength(2));
      expect(checkpoints.first.type, LotCheckpointType.separation);
      expect(checkpoints.last.type, LotCheckpointType.conference);

      final persisted = await repository.findById('cp-sep');
      expect(persisted?.type, LotCheckpointType.separation);
      expect(persisted?.status, LotCheckpointStatus.completed);
      expect(persisted?.occurredAt, DateTime(2026, 3, 14, 8));
      expect(persisted?.responsibleTeamMemberId, 'member-1');
      expect(persisted?.observation, 'material separado');
      expect(persisted?.quantityChecked, 4);

      await repository.delete('cp-sep');
      expect(await repository.findById('cp-sep'), isNull);
    });

    test('checkpoint pending persiste round-trip', () async {
      await repository.insert(
        LotCheckpoint(
          id: 'cp-1',
          lotId: 'lot-1',
          type: LotCheckpointType.separation,
          status: LotCheckpointStatus.pending,
          occurredAt: DateTime(2026, 3, 14, 8),
          createdAt: stamp,
        ),
      );

      final persisted = await repository.findById('cp-1');
      expect(persisted?.status, LotCheckpointStatus.pending);
      expect(persisted?.quantityChecked, isNull);
    });

    test('FK set null limpa responsável quando o membro é apagado', () async {
      await repository.insert(
        LotCheckpoint(
          id: 'cp-1',
          lotId: 'lot-1',
          type: LotCheckpointType.separation,
          status: LotCheckpointStatus.completed,
          occurredAt: DateTime(2026, 3, 14, 8),
          responsibleTeamMemberId: 'member-1',
          createdAt: stamp,
        ),
      );

      await (database.delete(
        database.teamMembers,
      )..where((row) => row.id.equals('member-1'))).go();

      final persisted = await repository.findById('cp-1');
      expect(persisted?.responsibleTeamMemberId, isNull);
      expect(persisted?.type, LotCheckpointType.separation);
    });

    test('FK cascade apaga checkpoints quando o lote é apagado', () async {
      await repository.insert(
        LotCheckpoint(
          id: 'cp-1',
          lotId: 'lot-1',
          type: LotCheckpointType.separation,
          status: LotCheckpointStatus.completed,
          occurredAt: DateTime(2026, 3, 14, 8),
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
