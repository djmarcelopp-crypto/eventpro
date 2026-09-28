import 'package:eventpro/features/operations/models/lot_movement_kind.dart';
import 'package:eventpro/features/operations/models/lot_movement_operation_result.dart';
import 'package:eventpro/features/operations/models/lot_vehicle.dart';
import 'package:eventpro/features/operations/models/operational_lot.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/operations/utils/lot_movement_service.dart';
import 'package:eventpro/features/operations/utils/lot_movement_validator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_lot_movement_repository.dart';
import '../fakes/fake_lot_vehicle_repository.dart';
import '../fakes/fake_operational_lot_repository.dart';

void main() {
  final fixedNow = DateTime(2026, 8, 1, 12);
  final earlier = DateTime(2024, 1, 1);

  late FakeOperationalLotRepository lotRepository;
  late FakeLotVehicleRepository vehicleRepository;
  late FakeLotMovementRepository movementRepository;

  LotMovementService buildService({DateTime? now}) {
    return LotMovementService(
      movementRepository: movementRepository,
      lotRepository: lotRepository,
      vehicleRepository: vehicleRepository,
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

  LotVehicle buildLotVehicle({
    String id = 'lv-1',
    String lotId = 'lot-1',
    String vehicleId = 'veh-1',
    String plate = 'ABC1D23',
  }) {
    return LotVehicle(
      id: id,
      lotId: lotId,
      vehicleId: vehicleId,
      plate: plate,
      createdAt: earlier,
      updatedAt: earlier,
    );
  }

  setUp(() {
    lotRepository = FakeOperationalLotRepository();
    vehicleRepository = FakeLotVehicleRepository();
    movementRepository = FakeLotMovementRepository();
  });

  Future<void> seedLotWithVehicle({
    String lotId = 'lot-1',
    OperationalLotStatus status = OperationalLotStatus.planned,
  }) async {
    await lotRepository.insert(buildLot(id: lotId, status: status));
    await vehicleRepository.insert(buildLotVehicle(lotId: lotId));
  }

  group('register', () {
    test('movimento de saída registra o veículo', () async {
      await seedLotWithVehicle();

      final result = await buildService().register(
        lotId: 'lot-1',
        kind: LotMovementKind.departure,
        lotVehicleId: 'lv-1',
        occurredAt: DateTime(2026, 8, 1, 9),
        responsibleTeamMemberId: 'member-1',
        notes: 'saída confirmada',
      );

      expect(result.isSuccess, isTrue);
      final movement = result.movement!;
      expect(movement.kind, LotMovementKind.departure);
      expect(movement.lotVehicleId, 'lv-1');
      expect(movement.lotId, 'lot-1');
      expect(movement.occurredAt, DateTime(2026, 8, 1, 9));
      expect(movement.responsibleTeamMemberId, 'member-1');
      expect(movement.notes, 'saída confirmada');

      final persisted = await movementRepository.listByLotId('lot-1');
      expect(persisted, hasLength(1));
      expect(persisted.single.kind, LotMovementKind.departure);
    });

    test('movimento de retorno registra o veículo', () async {
      await seedLotWithVehicle();

      final result = await buildService().register(
        lotId: 'lot-1',
        kind: LotMovementKind.returning,
        lotVehicleId: 'lv-1',
        occurredAt: DateTime(2026, 8, 1, 23),
      );

      expect(result.isSuccess, isTrue);
      expect(result.movement!.kind, LotMovementKind.returning);
      expect(result.movement!.lotVehicleId, 'lv-1');
    });

    test(
      'movimento sem veículo é permitido quando o lote não possui veículos',
      () async {
        await lotRepository.insert(buildLot());

        final result = await buildService().register(
          lotId: 'lot-1',
          kind: LotMovementKind.departure,
          occurredAt: DateTime(2026, 8, 1, 9),
        );

        expect(result.isSuccess, isTrue);
        expect(result.movement!.lotVehicleId, isNull);
      },
    );

    test('exige veículo quando o lote possui veículos', () async {
      await seedLotWithVehicle();

      final result = await buildService().register(
        lotId: 'lot-1',
        kind: LotMovementKind.departure,
        occurredAt: DateTime(2026, 8, 1, 9),
      );

      expect(result.status, LotMovementOperationStatus.validationFailed);
      expect(
        result.errors,
        contains(LotMovementValidator.vehicleRequiredWhenLotHasVehiclesError),
      );
      expect(await movementRepository.listByLotId('lot-1'), isEmpty);
    });

    test('rejeita veículo que não pertence ao lote', () async {
      await seedLotWithVehicle();

      final result = await buildService().register(
        lotId: 'lot-1',
        kind: LotMovementKind.departure,
        lotVehicleId: 'lv-other',
        occurredAt: DateTime(2026, 8, 1, 9),
      );

      expect(result.status, LotMovementOperationStatus.validationFailed);
      expect(result.errors, contains(LotMovementService.vehicleNotInLotError));
    });

    test('lote inexistente retorna notFound', () async {
      final result = await buildService().register(
        lotId: 'missing',
        kind: LotMovementKind.departure,
        occurredAt: fixedNow,
      );

      expect(result.status, LotMovementOperationStatus.notFound);
    });

    test('lote finalizado rejeita novos movimentos', () async {
      await seedLotWithVehicle(status: OperationalLotStatus.finalized);

      final result = await buildService().register(
        lotId: 'lot-1',
        kind: LotMovementKind.departure,
        lotVehicleId: 'lv-1',
        occurredAt: fixedNow,
      );

      expect(result.status, LotMovementOperationStatus.lotClosed);
      expect(result.message, LotMovementOperationResult.lotClosedError);
    });

    test('lote cancelado rejeita novos movimentos', () async {
      await seedLotWithVehicle(status: OperationalLotStatus.cancelled);

      final result = await buildService().register(
        lotId: 'lot-1',
        kind: LotMovementKind.departure,
        lotVehicleId: 'lv-1',
        occurredAt: fixedNow,
      );

      expect(result.status, LotMovementOperationStatus.lotClosed);
    });

    test('movimento com data futura é rejeitado', () async {
      await seedLotWithVehicle();

      final result = await buildService().register(
        lotId: 'lot-1',
        kind: LotMovementKind.departure,
        lotVehicleId: 'lv-1',
        occurredAt: DateTime(2026, 12, 31),
      );

      expect(result.status, LotMovementOperationStatus.validationFailed);
      expect(
        result.errors,
        contains(LotMovementValidator.occurredAtInFutureError),
      );
    });

    test('responsável vazio é rejeitado', () async {
      await seedLotWithVehicle();

      final result = await buildService().register(
        lotId: 'lot-1',
        kind: LotMovementKind.departure,
        lotVehicleId: 'lv-1',
        occurredAt: fixedNow,
        responsibleTeamMemberId: '   ',
      );

      expect(result.status, LotMovementOperationStatus.validationFailed);
      expect(
        result.errors,
        contains(LotMovementValidator.responsibleEmptyError),
      );
    });

    test('falha ao persistir o movimento retorna failure', () async {
      await seedLotWithVehicle();
      movementRepository.shouldFailOnNextOperation = true;

      final result = await buildService().register(
        lotId: 'lot-1',
        kind: LotMovementKind.departure,
        lotVehicleId: 'lv-1',
        occurredAt: fixedNow,
      );

      expect(result.status, LotMovementOperationStatus.failure);
    });

    test('occurredAt é preenchido pelo relógio quando omitido', () async {
      await seedLotWithVehicle();

      final result = await buildService(now: fixedNow).register(
        lotId: 'lot-1',
        kind: LotMovementKind.departure,
        lotVehicleId: 'lv-1',
      );

      expect(result.isSuccess, isTrue);
      expect(result.movement!.occurredAt, fixedNow);
    });
  });

  group('registerArrival (checkpoint de chegada)', () {
    test('registra a chegada com o veículo', () async {
      await seedLotWithVehicle();

      final result = await buildService().registerArrival(
        lotId: 'lot-1',
        lotVehicleId: 'lv-1',
        occurredAt: DateTime(2026, 8, 1, 10),
        responsibleTeamMemberId: 'member-1',
        notes: 'chegada no local',
      );

      expect(result.isSuccess, isTrue);
      expect(result.movement!.kind, LotMovementKind.arrival);
      expect(result.movement!.lotVehicleId, 'lv-1');
      expect(result.movement!.occurredAt, DateTime(2026, 8, 1, 10));
      expect(result.movement!.responsibleTeamMemberId, 'member-1');
      expect(result.movement!.notes, 'chegada no local');

      final persisted = await movementRepository.listByLotId('lot-1');
      expect(persisted, hasLength(1));
      expect(persisted.single.kind, LotMovementKind.arrival);
    });

    test(
      'registra a chegada sem veículo quando o lote não possui veículos',
      () async {
        await lotRepository.insert(buildLot());

        final result = await buildService().registerArrival(
          lotId: 'lot-1',
          occurredAt: DateTime(2026, 8, 1, 10),
        );

        expect(result.isSuccess, isTrue);
        expect(result.movement!.kind, LotMovementKind.arrival);
        expect(result.movement!.lotVehicleId, isNull);
      },
    );

    test('exige veículo na chegada quando o lote possui veículos', () async {
      await seedLotWithVehicle();

      final result = await buildService().registerArrival(
        lotId: 'lot-1',
        occurredAt: DateTime(2026, 8, 1, 10),
      );

      expect(result.status, LotMovementOperationStatus.validationFailed);
      expect(
        result.errors,
        contains(LotMovementValidator.vehicleRequiredWhenLotHasVehiclesError),
      );
    });

    test('rejeita veículo fora do lote', () async {
      await seedLotWithVehicle();

      final result = await buildService().registerArrival(
        lotId: 'lot-1',
        lotVehicleId: 'lv-other',
        occurredAt: DateTime(2026, 8, 1, 10),
      );

      expect(result.status, LotMovementOperationStatus.validationFailed);
      expect(result.errors, contains(LotMovementService.vehicleNotInLotError));
    });

    test('rejeita chegada com data futura', () async {
      await seedLotWithVehicle();

      final result = await buildService().registerArrival(
        lotId: 'lot-1',
        lotVehicleId: 'lv-1',
        occurredAt: DateTime(2026, 12, 31),
      );

      expect(result.status, LotMovementOperationStatus.validationFailed);
      expect(
        result.errors,
        contains(LotMovementValidator.occurredAtInFutureError),
      );
    });

    test('rejeita responsável vazio', () async {
      await seedLotWithVehicle();

      final result = await buildService().registerArrival(
        lotId: 'lot-1',
        lotVehicleId: 'lv-1',
        occurredAt: fixedNow,
        responsibleTeamMemberId: '   ',
      );

      expect(result.status, LotMovementOperationStatus.validationFailed);
      expect(
        result.errors,
        contains(LotMovementValidator.responsibleEmptyError),
      );
    });

    test('rejeita chegada em lote finalizado', () async {
      await seedLotWithVehicle(status: OperationalLotStatus.finalized);

      final result = await buildService().registerArrival(
        lotId: 'lot-1',
        lotVehicleId: 'lv-1',
        occurredAt: fixedNow,
      );

      expect(result.status, LotMovementOperationStatus.lotClosed);
    });

    test('rejeita chegada em lote cancelado', () async {
      await seedLotWithVehicle(status: OperationalLotStatus.cancelled);

      final result = await buildService().registerArrival(
        lotId: 'lot-1',
        lotVehicleId: 'lv-1',
        occurredAt: fixedNow,
      );

      expect(result.status, LotMovementOperationStatus.lotClosed);
    });

    test('lote inexistente retorna notFound', () async {
      final result = await buildService().registerArrival(
        lotId: 'missing',
        occurredAt: fixedNow,
      );

      expect(result.status, LotMovementOperationStatus.notFound);
    });

    test('falha ao persistir retorna failure', () async {
      await seedLotWithVehicle();
      movementRepository.shouldFailOnNextOperation = true;

      final result = await buildService().registerArrival(
        lotId: 'lot-1',
        lotVehicleId: 'lv-1',
        occurredAt: fixedNow,
      );

      expect(result.status, LotMovementOperationStatus.failure);
    });
  });

  group('convenience methods', () {
    test('registerDeparture registra uma saída', () async {
      await seedLotWithVehicle();

      final result = await buildService().registerDeparture(
        lotId: 'lot-1',
        lotVehicleId: 'lv-1',
        occurredAt: DateTime(2026, 8, 1, 9),
      );

      expect(result.isSuccess, isTrue);
      expect(result.movement!.kind, LotMovementKind.departure);
    });

    test('registerReturn registra um retorno', () async {
      await seedLotWithVehicle();

      final result = await buildService().registerReturn(
        lotId: 'lot-1',
        lotVehicleId: 'lv-1',
        occurredAt: DateTime(2026, 8, 1, 23),
      );

      expect(result.isSuccess, isTrue);
      expect(result.movement!.kind, LotMovementKind.returning);
    });
  });
}
