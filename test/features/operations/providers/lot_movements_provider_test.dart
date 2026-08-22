import 'package:eventpro/features/operations/models/lot_movement_kind.dart';
import 'package:eventpro/features/operations/models/lot_movement_operation_result.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/operations/providers/lot_movements_provider.dart';
import 'package:eventpro/features/operations/providers/operational_lots_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_lot_movement_repository.dart';
import '../fakes/fake_lot_vehicle_repository.dart';
import '../fakes/fake_operational_lot_repository.dart';
import '../operations_test_helpers.dart';
import 'operations_provider_overrides.dart';

void main() {
  final fixedNow = DateTime(2026, 8, 1, 12);

  late FakeOperationalLotRepository lotRepository;
  late FakeLotMovementRepository movementRepository;
  late FakeLotVehicleRepository lotVehicleRepository;
  late ProviderContainer container;

  setUp(() async {
    lotRepository = FakeOperationalLotRepository();
    movementRepository = FakeLotMovementRepository();
    lotVehicleRepository = FakeLotVehicleRepository();
    container = ProviderContainer(
      overrides: operationsProviderOverrides(
        lotRepository: lotRepository,
        movementRepository: movementRepository,
        lotVehicleRepository: lotVehicleRepository,
        clock: () => fixedNow,
      ),
    );
    await container.read(operationalLotsProvider.future);
  });

  tearDown(() => container.dispose());

  Future<void> seedLotWithVehicle({
    String lotId = 'lot-1',
    OperationalLotStatus status = OperationalLotStatus.planned,
  }) async {
    lotRepository.insert(buildOperationalLot(id: lotId, status: status));
    lotVehicleRepository.insert(
      buildLotVehicle(id: 'lv-1', lotId: lotId),
    );
    await container.read(operationalLotsProvider.notifier).reload();
  }

  group('LotMovementsNotifier', () {
    test('carrega os movimentos do lote', () async {
      movementRepository.insert(
        buildLotMovement(id: 'lm-1', lotId: 'lot-1'),
      );
      movementRepository.insert(
        buildLotMovement(
          id: 'lm-2',
          lotId: 'lot-1',
          kind: LotMovementKind.returning,
          occurredAt: DateTime(2026, 3, 14, 22),
        ),
      );

      final items = await container.read(lotMovementsProvider('lot-1').future);

      expect(items, hasLength(2));
      expect(items.first.kind, LotMovementKind.departure);
    });

    test('registra saída no lote', () async {
      await seedLotWithVehicle();

      final result = await container
          .read(lotMovementsProvider('lot-1').notifier)
          .registerDeparture(
            lotVehicleId: 'lv-1',
            responsibleTeamMemberId: 'tm-1',
          );

      expect(result.isSuccess, isTrue);
      expect(result.movement!.kind, LotMovementKind.departure);
      final items = container.read(lotMovementsProvider('lot-1')).value!;
      expect(items, hasLength(1));
      expect(items.first.lotVehicleId, 'lv-1');
    });

    test('registra retorno no lote', () async {
      await seedLotWithVehicle();

      final result = await container
          .read(lotMovementsProvider('lot-1').notifier)
          .registerReturn(
            lotVehicleId: 'lv-1',
            responsibleTeamMemberId: 'tm-1',
          );

      expect(result.isSuccess, isTrue);
      expect(result.movement!.kind, LotMovementKind.returning);
      final items = container.read(lotMovementsProvider('lot-1')).value!;
      expect(items.single.kind, LotMovementKind.returning);
    });

    test('registra chegada no lote com veículo', () async {
      await seedLotWithVehicle(status: OperationalLotStatus.inOperation);

      final result = await container
          .read(lotMovementsProvider('lot-1').notifier)
          .registerArrival(
            lotVehicleId: 'lv-1',
            responsibleTeamMemberId: 'tm-1',
          );

      expect(result.isSuccess, isTrue);
      expect(result.movement!.kind, LotMovementKind.arrival);
      final items = container.read(lotMovementsProvider('lot-1')).value!;
      expect(items.single.kind, LotMovementKind.arrival);
      expect(items.single.lotVehicleId, 'lv-1');
    });

    test('chegada com data futura é rejeitada', () async {
      await seedLotWithVehicle(status: OperationalLotStatus.inOperation);
      final futureDate = DateTime.now().add(const Duration(hours: 1));

      final result = await container
          .read(lotMovementsProvider('lot-1').notifier)
          .registerArrival(
            lotVehicleId: 'lv-1',
            occurredAt: futureDate,
          );

      expect(result.status, LotMovementOperationStatus.validationFailed);
      expect(
        result.errors,
        contains('O movimento não pode estar no futuro'),
      );
      expect(container.read(lotMovementsProvider('lot-1')).value, isEmpty);
    });

    test('chegada sem veículo quando o lote exige veículo é rejeitada',
        () async {
      await seedLotWithVehicle(status: OperationalLotStatus.inOperation);

      final result = await container
          .read(lotMovementsProvider('lot-1').notifier)
          .registerArrival();

      expect(result.status, LotMovementOperationStatus.validationFailed);
      expect(container.read(lotMovementsProvider('lot-1')).value, isEmpty);
    });

    test('lote finalizado rejeita novos movimentos', () async {
      await seedLotWithVehicle(
        status: OperationalLotStatus.finalized,
      );

      final result = await container
          .read(lotMovementsProvider('lot-1').notifier)
          .registerDeparture(lotVehicleId: 'lv-1');

      expect(result.status, LotMovementOperationStatus.lotClosed);
      expect(container.read(lotMovementsProvider('lot-1')).value, isEmpty);
    });

    test('veículo que não pertence ao lote é rejeitado', () async {
      await seedLotWithVehicle();

      final result = await container
          .read(lotMovementsProvider('lot-1').notifier)
          .registerDeparture(lotVehicleId: 'lv-999');

      expect(result.status, LotMovementOperationStatus.validationFailed);
      expect(
        result.errors,
        contains(
          'O veículo informado não pertence a este lote',
        ),
      );
    });

    test('lote com veículo exige veículo informado', () async {
      await seedLotWithVehicle();

      final result = await container
          .read(lotMovementsProvider('lot-1').notifier)
          .registerDeparture();

      expect(result.status, LotMovementOperationStatus.validationFailed);
      expect(container.read(lotMovementsProvider('lot-1')).value, isEmpty);
    });

    test('lote sem veículos permite movimento sem veículo', () async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));

      final result = await container
          .read(lotMovementsProvider('lot-1').notifier)
          .registerDeparture(responsibleTeamMemberId: 'tm-1');

      expect(result.isSuccess, isTrue);
      expect(result.movement!.lotVehicleId, isNull);
    });

    test('lote inexistente retorna notFound', () async {
      final result = await container
          .read(lotMovementsProvider('missing').notifier)
          .registerDeparture();

      expect(result.status, LotMovementOperationStatus.notFound);
    });
  });
}
