import 'package:eventpro/features/operations/models/lot_checkpoint_operation_result.dart';
import 'package:eventpro/features/operations/models/lot_checkpoint_status.dart';
import 'package:eventpro/features/operations/models/lot_checkpoint_type.dart';
import 'package:eventpro/features/operations/models/operational_lot.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/operations/utils/lot_checkpoint_service.dart';
import 'package:eventpro/features/operations/utils/lot_checkpoint_transitions.dart';
import 'package:eventpro/features/operations/utils/lot_checkpoint_validator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_lot_checkpoint_repository.dart';
import '../fakes/fake_operational_lot_repository.dart';

void main() {
  final fixedNow = DateTime(2026, 8, 1, 12);
  final earlier = DateTime(2024, 1, 1);

  late FakeOperationalLotRepository lotRepository;
  late FakeLotCheckpointRepository checkpointRepository;

  LotCheckpointService buildService({DateTime? now}) {
    return LotCheckpointService(
      checkpointRepository: checkpointRepository,
      lotRepository: lotRepository,
      clock: () => now ?? fixedNow,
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
    checkpointRepository = FakeLotCheckpointRepository();
  });

  Future<void> seedLot({
    String lotId = 'lot-1',
    OperationalLotStatus status = OperationalLotStatus.planned,
  }) async {
    await lotRepository.insert(buildLot(id: lotId, status: status));
  }

  Future<void> completeCycle(LotCheckpointService service) async {
    for (final type in LotCheckpointTransitions.cycle) {
      final result = await service.register(
        lotId: 'lot-1',
        type: type,
        occurredAt: fixedNow,
      );
      expect(result.isSuccess, isTrue, reason: 'falhou em $type');
    }
  }

  group('register — ciclo logístico', () {
    test('primeira etapa (separation) é registrada com sucesso', () async {
      await seedLot();

      final result = await buildService().register(
        lotId: 'lot-1',
        type: LotCheckpointType.separation,
        occurredAt: DateTime(2026, 8, 1, 9),
        responsibleTeamMemberId: 'member-1',
        observation: 'material separado',
        quantityChecked: 4,
      );

      expect(result.isSuccess, isTrue);
      final checkpoint = result.checkpoint!;
      expect(checkpoint.type, LotCheckpointType.separation);
      expect(checkpoint.status, LotCheckpointStatus.completed);
      expect(checkpoint.responsibleTeamMemberId, 'member-1');
      expect(checkpoint.observation, 'material separado');
      expect(checkpoint.quantityChecked, 4);
      expect(checkpoint.occurredAt, DateTime(2026, 8, 1, 9));
    });

    test('fluxo linear completo passa por todas as 9 etapas', () async {
      await seedLot();
      await completeCycle(buildService());

      final checkpoints = await checkpointRepository.listByLotId('lot-1');
      expect(checkpoints, hasLength(9));
      expect(
        checkpoints.map((item) => item.type),
        LotCheckpointTransitions.cycle,
      );
    });

    test('pulo de etapa é rejeitado (invalidTransition)', () async {
      await seedLot();

      final result = await buildService().register(
        lotId: 'lot-1',
        type: LotCheckpointType.conference,
        occurredAt: fixedNow,
      );

      expect(result.status, LotCheckpointOperationStatus.invalidTransition);
      expect(await checkpointRepository.listByLotId('lot-1'), isEmpty);
    });

    test('regressão é rejeitada (invalidTransition)', () async {
      await seedLot();
      final service = buildService();
      await service.register(
        lotId: 'lot-1',
        type: LotCheckpointType.separation,
        occurredAt: fixedNow,
      );

      final result = await service.register(
        lotId: 'lot-1',
        type: LotCheckpointType.separation,
        occurredAt: fixedNow,
      );

      expect(result.status, LotCheckpointOperationStatus.invalidTransition);
    });

    test('checkpoint pode ser registrado mais de uma vez', () async {
      await seedLot();
      final service = buildService();
      for (final type in const [
        LotCheckpointType.separation,
        LotCheckpointType.conference,
        LotCheckpointType.loading,
        LotCheckpointType.inTransit,
        LotCheckpointType.delivery,
      ]) {
        final result = await service.register(
          lotId: 'lot-1',
          type: type,
          occurredAt: fixedNow,
        );
        expect(result.isSuccess, isTrue, reason: 'falhou em $type');
      }

      final first = await service.register(
        lotId: 'lot-1',
        type: LotCheckpointType.checkpoint,
        occurredAt: fixedNow,
      );
      expect(first.isSuccess, isTrue);
      final second = await service.register(
        lotId: 'lot-1',
        type: LotCheckpointType.checkpoint,
        occurredAt: fixedNow,
      );
      expect(second.isSuccess, isTrue);
    });

    test('finalization é terminal — nada é aceito depois', () async {
      await seedLot();
      final service = buildService();
      await completeCycle(service);

      final afterFinalization = await service.register(
        lotId: 'lot-1',
        type: LotCheckpointType.returning,
        occurredAt: fixedNow,
      );

      expect(
        afterFinalization.status,
        LotCheckpointOperationStatus.invalidTransition,
      );
    });

    test('lote finalizado não aceita checkpoints (lotClosed)', () async {
      await seedLot(status: OperationalLotStatus.finalized);

      final result = await buildService().register(
        lotId: 'lot-1',
        type: LotCheckpointType.separation,
        occurredAt: fixedNow,
      );

      expect(result.status, LotCheckpointOperationStatus.lotClosed);
    });

    test('lote cancelado não aceita checkpoints (lotClosed)', () async {
      await seedLot(status: OperationalLotStatus.cancelled);

      final result = await buildService().register(
        lotId: 'lot-1',
        type: LotCheckpointType.separation,
        occurredAt: fixedNow,
      );

      expect(result.status, LotCheckpointOperationStatus.lotClosed);
    });

    test('lote inexistente retorna notFound', () async {
      final result = await buildService().register(
        lotId: 'lot-404',
        type: LotCheckpointType.separation,
        occurredAt: fixedNow,
      );

      expect(result.status, LotCheckpointOperationStatus.notFound);
    });

    test('data/hora no futuro é rejeitada (validationFailed)', () async {
      await seedLot();

      final result = await buildService().register(
        lotId: 'lot-1',
        type: LotCheckpointType.separation,
        occurredAt: DateTime(2030, 1, 1),
      );

      expect(result.status, LotCheckpointOperationStatus.validationFailed);
      expect(
        result.errors,
        contains(LotCheckpointValidator.occurredAtInFutureError),
      );
    });

    test(
      'quantidade conferida negativa é rejeitada (validationFailed)',
      () async {
        await seedLot();

        final result = await buildService().register(
          lotId: 'lot-1',
          type: LotCheckpointType.conference,
          occurredAt: DateTime(2026, 8, 1, 9),
          quantityChecked: -1,
        );

        expect(result.status, LotCheckpointOperationStatus.validationFailed);
        expect(
          result.errors,
          contains(LotCheckpointValidator.quantityNegativeError),
        );
      },
    );

    test('falha de persistência retorna failure', () async {
      await seedLot();
      checkpointRepository.shouldFailOnNextOperation = true;

      final result = await buildService().register(
        lotId: 'lot-1',
        type: LotCheckpointType.separation,
        occurredAt: fixedNow,
      );

      expect(result.status, LotCheckpointOperationStatus.failure);
    });
  });

  group('logisticsStateOf — situação logística derivada', () {
    test('sem checkpoints: ciclo não iniciado, próximo é separation', () async {
      await seedLot();

      final state = await buildService().logisticsStateOf('lot-1');

      expect(state.currentStep, isNull);
      expect(state.nextStep, LotCheckpointType.separation);
      expect(state.completedSteps, isEmpty);
      expect(state.isComplete, isFalse);
    });

    test('após uma etapa: currentStep correto e próximo avançado', () async {
      await seedLot();
      final service = buildService();
      await service.register(
        lotId: 'lot-1',
        type: LotCheckpointType.separation,
        occurredAt: DateTime(2026, 8, 1, 9),
      );
      await service.register(
        lotId: 'lot-1',
        type: LotCheckpointType.conference,
        occurredAt: DateTime(2026, 8, 1, 10),
      );

      final state = await service.logisticsStateOf('lot-1');

      expect(state.currentStep, LotCheckpointType.conference);
      expect(state.nextStep, LotCheckpointType.loading);
      expect(state.completedSteps, const [
        LotCheckpointType.separation,
        LotCheckpointType.conference,
      ]);
      expect(state.isStepCompleted(LotCheckpointType.separation), isTrue);
      expect(state.isStepCompleted(LotCheckpointType.loading), isFalse);
    });

    test('ciclo completo: isComplete true e nextStep null', () async {
      await seedLot();
      final service = buildService();
      await completeCycle(service);

      final state = await service.logisticsStateOf('lot-1');

      expect(state.currentStep, LotCheckpointType.finalization);
      expect(state.nextStep, isNull);
      expect(state.isComplete, isTrue);
      expect(state.completedSteps, hasLength(9));
    });

    test('checkpoint pendente não avança o ciclo', () async {
      await seedLot();
      final service = buildService();
      await service.register(
        lotId: 'lot-1',
        type: LotCheckpointType.separation,
        occurredAt: DateTime(2026, 8, 1, 9),
        status: LotCheckpointStatus.pending,
      );

      final state = await service.logisticsStateOf('lot-1');

      expect(state.currentStep, isNull);
      expect(state.nextStep, LotCheckpointType.separation);
      expect(state.completedSteps, isEmpty);
    });
  });

  group('checkpoint', () {
    test(
      'registro pendente da primeira etapa também respeita a ordem',
      () async {
        await seedLot();

        final result = await buildService().register(
          lotId: 'lot-1',
          type: LotCheckpointType.separation,
          status: LotCheckpointStatus.pending,
          occurredAt: DateTime(2026, 8, 1, 9),
        );

        expect(result.isSuccess, isTrue);
        expect(result.checkpoint!.status, LotCheckpointStatus.pending);
      },
    );
  });
}
