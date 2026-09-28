import 'package:eventpro/features/operations/models/lot_checkpoint.dart';
import 'package:eventpro/features/operations/models/lot_checkpoint_status.dart';
import 'package:eventpro/features/operations/models/lot_checkpoint_type.dart';
import 'package:eventpro/features/operations/models/lot_movement.dart';
import 'package:eventpro/features/operations/models/lot_movement_kind.dart';
import 'package:eventpro/features/operations/models/lot_status_history_entry.dart';
import 'package:eventpro/features/operations/models/operational_lot_history_entry.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/operations/utils/operational_lot_history_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_lot_checkpoint_repository.dart';
import '../fakes/fake_lot_movement_repository.dart';
import '../fakes/fake_lot_status_history_repository.dart';

void main() {
  final stamp = DateTime(2026, 8, 1, 12);

  late FakeLotStatusHistoryRepository statusHistoryRepository;
  late FakeLotMovementRepository movementRepository;
  late FakeLotCheckpointRepository checkpointRepository;

  OperationalLotHistoryService buildService() {
    return OperationalLotHistoryService(
      statusHistoryRepository: statusHistoryRepository,
      movementRepository: movementRepository,
      checkpointRepository: checkpointRepository,
    );
  }

  setUp(() {
    statusHistoryRepository = FakeLotStatusHistoryRepository();
    movementRepository = FakeLotMovementRepository();
    checkpointRepository = FakeLotCheckpointRepository();
  });

  test('agrega status, movimento e checkpoint em ordem cronológica', () async {
    await statusHistoryRepository.insert(
      LotStatusHistoryEntry(
        id: 'h-1',
        lotId: 'lot-1',
        fromStatus: OperationalLotStatus.planned,
        toStatus: OperationalLotStatus.preparing,
        changedAt: DateTime(2026, 8, 1, 8),
        createdAt: stamp,
      ),
    );
    await checkpointRepository.insert(
      LotCheckpoint(
        id: 'c-1',
        lotId: 'lot-1',
        type: LotCheckpointType.separation,
        status: LotCheckpointStatus.completed,
        occurredAt: DateTime(2026, 8, 1, 9),
        createdAt: stamp,
      ),
    );
    await movementRepository.insert(
      LotMovement(
        id: 'm-1',
        lotId: 'lot-1',
        kind: LotMovementKind.departure,
        occurredAt: DateTime(2026, 8, 1, 10),
        createdAt: stamp,
      ),
    );

    final events = await buildService().historyOf('lot-1');

    expect(events, hasLength(3));
    expect(events[0].kind, OperationalLotHistoryEventKind.statusChange);
    expect(events[0].description, 'Planejado → Em preparação');
    expect(events[1].kind, OperationalLotHistoryEventKind.checkpoint);
    expect(events[1].description, 'Checkpoint: Separação');
    expect(events[2].kind, OperationalLotHistoryEventKind.movement);
    expect(events[2].description, 'Movimento: Saída');
  });

  test('carrega responsável e observação como campos estruturados', () async {
    await movementRepository.insert(
      LotMovement(
        id: 'm-1',
        lotId: 'lot-1',
        kind: LotMovementKind.arrival,
        occurredAt: DateTime(2026, 8, 1, 10),
        responsibleTeamMemberId: 'member-1',
        notes: 'chegada no local',
        createdAt: stamp,
      ),
    );

    final events = await buildService().historyOf('lot-1');

    final movementEvent = events.single;
    expect(movementEvent.responsibleTeamMemberId, 'member-1');
    expect(movementEvent.observation, 'chegada no local');
    expect(movementEvent.sourceId, 'm-1');
  });

  test('lote sem eventos retorna lista vazia', () async {
    final events = await buildService().historyOf('lot-404');
    expect(events, isEmpty);
  });
}
