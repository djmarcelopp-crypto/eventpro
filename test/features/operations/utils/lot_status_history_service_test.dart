import 'package:eventpro/features/operations/models/lot_status_history_operation_result.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/operations/utils/lot_status_history_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_lot_status_history_repository.dart';

void main() {
  final fixedNow = DateTime(2026, 8, 1, 12);

  late FakeLotStatusHistoryRepository historyRepository;

  LotStatusHistoryService buildService({DateTime? now}) {
    return LotStatusHistoryService(
      historyRepository: historyRepository,
      clock: () => now ?? fixedNow,
    );
  }

  setUp(() {
    historyRepository = FakeLotStatusHistoryRepository();
  });

  group('record', () {
    test(
      'registra uma transição de status com responsável e observação',
      () async {
        final result = await buildService().record(
          lotId: 'lot-1',
          fromStatus: OperationalLotStatus.planned,
          toStatus: OperationalLotStatus.preparing,
          changedAt: DateTime(2026, 8, 1, 9),
          responsibleTeamMemberId: 'member-1',
          observation: 'iniciando separação',
        );

        expect(result.isSuccess, isTrue);
        final entry = result.entry!;
        expect(entry.lotId, 'lot-1');
        expect(entry.fromStatus, OperationalLotStatus.planned);
        expect(entry.toStatus, OperationalLotStatus.preparing);
        expect(entry.changedAt, DateTime(2026, 8, 1, 9));
        expect(entry.responsibleTeamMemberId, 'member-1');
        expect(entry.observation, 'iniciando separação');
      },
    );

    test('usa o relógio quando changedAt não é informado', () async {
      final result = await buildService().record(
        lotId: 'lot-1',
        fromStatus: OperationalLotStatus.planned,
        toStatus: OperationalLotStatus.preparing,
      );

      expect(result.isSuccess, isTrue);
      expect(result.entry!.changedAt, fixedNow);
    });

    test('falha de persistência retorna failure', () async {
      historyRepository.shouldFailOnNextOperation = true;

      final result = await buildService().record(
        lotId: 'lot-1',
        fromStatus: OperationalLotStatus.planned,
        toStatus: OperationalLotStatus.preparing,
      );

      expect(result.status, LotStatusHistoryOperationStatus.failure);
    });
  });

  group('listByLotId', () {
    test('retorna o histórico ordenado por changedAt', () async {
      final service = buildService();
      await service.record(
        lotId: 'lot-1',
        fromStatus: OperationalLotStatus.planned,
        toStatus: OperationalLotStatus.preparing,
        changedAt: DateTime(2026, 8, 1, 9),
      );
      await service.record(
        lotId: 'lot-1',
        fromStatus: OperationalLotStatus.preparing,
        toStatus: OperationalLotStatus.ready,
        changedAt: DateTime(2026, 8, 1, 10),
      );
      await service.record(
        lotId: 'lot-2',
        fromStatus: OperationalLotStatus.planned,
        toStatus: OperationalLotStatus.preparing,
        changedAt: DateTime(2026, 8, 1, 11),
      );

      final entries = await service.listByLotId('lot-1');

      expect(entries, hasLength(2));
      expect(entries.first.toStatus, OperationalLotStatus.preparing);
      expect(entries.last.toStatus, OperationalLotStatus.ready);
    });
  });
}
