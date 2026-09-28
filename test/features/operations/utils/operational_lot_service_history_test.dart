import 'package:eventpro/features/operations/models/operational_lot.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/operations/utils/operational_lot_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../equipment/fakes/fake_equipment_repository.dart';
import '../../equipment/fakes/fake_quote_equipment_repository.dart';
import '../../logistics/fakes/fake_quote_vehicle_repository.dart';
import '../../logistics/fakes/fake_vehicle_repository.dart';
import '../../quotes/fakes/fake_quote_repository.dart';
import '../../team/fakes/fake_quote_team_repository.dart';
import '../../team/fakes/fake_team_member_repository.dart';
import '../../team/fakes/fake_team_role_repository.dart';
import '../fakes/fake_lot_status_history_repository.dart';
import '../fakes/fake_operational_lot_repository.dart';

void main() {
  final fixedNow = DateTime(2026, 8, 1, 12);
  final earlier = DateTime(2024, 1, 1);

  late FakeOperationalLotRepository lotRepository;
  late FakeLotStatusHistoryRepository historyRepository;

  OperationalLotService buildService({DateTime? now}) {
    return OperationalLotService(
      lotRepository: lotRepository,
      quoteRepository: FakeQuoteRepository(),
      quoteEquipmentRepository: FakeQuoteEquipmentRepository(),
      equipmentRepository: FakeEquipmentRepository(),
      quoteTeamRepository: FakeQuoteTeamRepository(),
      teamMemberRepository: FakeTeamMemberRepository(),
      teamRoleRepository: FakeTeamRoleRepository(),
      quoteVehicleRepository: FakeQuoteVehicleRepository(),
      vehicleRepository: FakeVehicleRepository(),
      clock: () => now ?? fixedNow,
      historyRepository: historyRepository,
    );
  }

  OperationalLot buildLot({
    String id = 'lot-1',
    OperationalLotStatus status = OperationalLotStatus.planned,
  }) {
    return OperationalLot(
      id: id,
      quoteId: 'quote-1',
      number: 'LOT-2026-0001',
      status: status,
      createdAt: earlier,
      updatedAt: earlier,
    );
  }

  setUp(() {
    lotRepository = FakeOperationalLotRepository();
    historyRepository = FakeLotStatusHistoryRepository();
  });

  group('OperationalLotService.transition — histórico (FASE 3F)', () {
    test('transição válida grava lot_status_history', () async {
      await lotRepository.insert(buildLot());

      final result = await buildService().transition(
        id: 'lot-1',
        to: OperationalLotStatus.preparing,
      );

      expect(result.isSuccess, isTrue);
      final entries = await historyRepository.listByLotId('lot-1');
      expect(entries, hasLength(1));
      expect(entries.single.fromStatus, OperationalLotStatus.planned);
      expect(entries.single.toStatus, OperationalLotStatus.preparing);
      expect(entries.single.changedAt, fixedNow);
    });

    test('transição com responsável e observação persiste os campos', () async {
      await lotRepository.insert(buildLot());

      final result = await buildService().transition(
        id: 'lot-1',
        to: OperationalLotStatus.preparing,
        responsibleTeamMemberId: 'member-1',
        observation: 'iniciando operação',
      );

      expect(result.isSuccess, isTrue);
      final entry = (await historyRepository.listByLotId('lot-1')).single;
      expect(entry.responsibleTeamMemberId, 'member-1');
      expect(entry.observation, 'iniciando operação');
    });

    test('fluxo completo gera sequência de histórico ordenada', () async {
      await lotRepository.insert(buildLot());
      final service = buildService();
      const flow = [
        OperationalLotStatus.preparing,
        OperationalLotStatus.ready,
        OperationalLotStatus.inOperation,
        OperationalLotStatus.returning,
        OperationalLotStatus.review,
        OperationalLotStatus.finalized,
      ];

      for (final status in flow) {
        final result = await service.transition(id: 'lot-1', to: status);
        expect(result.isSuccess, isTrue, reason: 'falhou em $status');
      }

      final entries = await historyRepository.listByLotId('lot-1');
      expect(entries, hasLength(flow.length));
      expect(entries.map((entry) => entry.toStatus), flow);
      expect(entries.last.fromStatus, OperationalLotStatus.review);
      expect(entries.last.toStatus, OperationalLotStatus.finalized);
    });

    test('transição inválida NÃO grava histórico', () async {
      await lotRepository.insert(buildLot());

      final result = await buildService().transition(
        id: 'lot-1',
        to: OperationalLotStatus.inOperation,
      );

      expect(result.status.name, 'invalidTransition');
      expect(await historyRepository.listByLotId('lot-1'), isEmpty);
    });

    test('cancelamento grava histórico de cancelled', () async {
      await lotRepository.insert(buildLot());

      final result = await buildService().cancel('lot-1');

      expect(result.isSuccess, isTrue);
      final entry = (await historyRepository.listByLotId('lot-1')).single;
      expect(entry.toStatus, OperationalLotStatus.cancelled);
      expect(entry.fromStatus, OperationalLotStatus.planned);
    });

    test(
      'sem historyRepository configurado a transição segue funcional',
      () async {
        await lotRepository.insert(buildLot());
        final service = OperationalLotService(
          lotRepository: lotRepository,
          quoteRepository: FakeQuoteRepository(),
          quoteEquipmentRepository: FakeQuoteEquipmentRepository(),
          equipmentRepository: FakeEquipmentRepository(),
          quoteTeamRepository: FakeQuoteTeamRepository(),
          teamMemberRepository: FakeTeamMemberRepository(),
          teamRoleRepository: FakeTeamRoleRepository(),
          quoteVehicleRepository: FakeQuoteVehicleRepository(),
          vehicleRepository: FakeVehicleRepository(),
          clock: () => fixedNow,
        );

        final result = await service.transition(
          id: 'lot-1',
          to: OperationalLotStatus.preparing,
        );

        expect(result.isSuccess, isTrue);
        final persisted = await lotRepository.findById('lot-1');
        expect(persisted!.status, OperationalLotStatus.preparing);
      },
    );
  });
}
