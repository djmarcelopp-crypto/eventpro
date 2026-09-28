import 'package:eventpro/features/operations/models/lot_equipment_item_operation_result.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/operations/providers/lot_equipment_items_controller.dart';
import 'package:eventpro/features/operations/providers/operational_lot_progress_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_lot_equipment_item_repository.dart';
import '../fakes/fake_operational_lot_repository.dart';
import '../operations_test_helpers.dart';
import 'operations_provider_overrides.dart';

void main() {
  final fixedNow = DateTime(2026, 8, 1, 12);

  late FakeOperationalLotRepository lotRepository;
  late FakeLotEquipmentItemRepository equipmentItemRepository;
  late ProviderContainer container;

  setUp(() {
    lotRepository = FakeOperationalLotRepository();
    equipmentItemRepository = FakeLotEquipmentItemRepository();
    container = ProviderContainer(
      overrides: operationsProviderOverrides(
        lotRepository: lotRepository,
        equipmentItemRepository: equipmentItemRepository,
        clock: () => fixedNow,
      ),
    );
  });

  tearDown(() => container.dispose());

  Future<void> seedItem({
    String lotId = 'lot-1',
    String itemId = 'lei-1',
    OperationalLotStatus status = OperationalLotStatus.preparing,
    int plannedQuantity = 10,
    int separatedQuantity = 0,
    int checkedQuantity = 0,
    int departureQuantity = 0,
    int returnQuantity = 0,
  }) async {
    lotRepository.insert(buildOperationalLot(id: lotId, status: status));
    equipmentItemRepository.insert(
      buildLotEquipmentItem(
        id: itemId,
        lotId: lotId,
        plannedQuantity: plannedQuantity,
        separatedQuantity: separatedQuantity,
        checkedQuantity: checkedQuantity,
        departureQuantity: departureQuantity,
        returnQuantity: returnQuantity,
      ),
    );
    await container.read(lotEquipmentItemsProvider(lotId).future);
  }

  group('LotEquipmentItemsNotifier — carregamento', () {
    test('carrega equipamentos do lote', () async {
      await seedItem();

      final items = container.read(lotEquipmentItemsProvider('lot-1')).value!;

      expect(items, hasLength(1));
      expect(items.first.equipmentName, 'Caixa de Som');
    });

    test('lote sem equipamentos retorna lista vazia', () async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));

      final items = await container.read(
        lotEquipmentItemsProvider('lot-1').future,
      );

      expect(items, isEmpty);
    });
  });

  group('LotEquipmentItemsNotifier — separação/conferência', () {
    test('recordSeparation válido persiste e atualiza o estado', () async {
      await seedItem();

      final result = await container
          .read(lotEquipmentItemsProvider('lot-1').notifier)
          .recordSeparation(itemId: 'lei-1', quantity: 6);

      expect(result.isSuccess, isTrue);
      final item = container
          .read(lotEquipmentItemsProvider('lot-1'))
          .value!
          .first;
      expect(item.separatedQuantity, 6);
      expect(
        (await equipmentItemRepository.findById('lei-1'))!.separatedQuantity,
        6,
      );
    });

    test('recordSeparation acima do planejado é rejeitado', () async {
      await seedItem();

      final result = await container
          .read(lotEquipmentItemsProvider('lot-1').notifier)
          .recordSeparation(itemId: 'lei-1', quantity: 11);

      expect(result.status, LotEquipmentItemOperationStatus.validationFailed);
      expect(result.errors, isNotEmpty);
      expect(
        container
            .read(lotEquipmentItemsProvider('lot-1'))
            .value!
            .first
            .separatedQuantity,
        0,
      );
    });

    test('recordCheck acima do separado é rejeitado', () async {
      await seedItem(separatedQuantity: 4);

      final result = await container
          .read(lotEquipmentItemsProvider('lot-1').notifier)
          .recordCheck(itemId: 'lei-1', quantity: 5);

      expect(result.status, LotEquipmentItemOperationStatus.validationFailed);
      expect(
        container
            .read(lotEquipmentItemsProvider('lot-1'))
            .value!
            .first
            .checkedQuantity,
        0,
      );
    });

    test('quantidade negativa é rejeitada', () async {
      await seedItem();

      final result = await container
          .read(lotEquipmentItemsProvider('lot-1').notifier)
          .recordSeparation(itemId: 'lei-1', quantity: -1);

      expect(result.status, LotEquipmentItemOperationStatus.validationFailed);
    });

    test('recordDeparture válido persiste', () async {
      await seedItem(separatedQuantity: 4, checkedQuantity: 4);

      final result = await container
          .read(lotEquipmentItemsProvider('lot-1').notifier)
          .recordDeparture(itemId: 'lei-1', quantity: 3);

      expect(result.isSuccess, isTrue);
      expect(
        container
            .read(lotEquipmentItemsProvider('lot-1'))
            .value!
            .first
            .departureQuantity,
        3,
      );
    });

    test('recordReturn acima da saída é rejeitado', () async {
      await seedItem(
        separatedQuantity: 4,
        checkedQuantity: 4,
        departureQuantity: 3,
      );

      final result = await container
          .read(lotEquipmentItemsProvider('lot-1').notifier)
          .recordReturn(itemId: 'lei-1', quantity: 4);

      expect(result.status, LotEquipmentItemOperationStatus.validationFailed);
      expect(
        container
            .read(lotEquipmentItemsProvider('lot-1'))
            .value!
            .first
            .returnQuantity,
        0,
      );
    });

    test('recordReturn válido persiste', () async {
      await seedItem(
        separatedQuantity: 4,
        checkedQuantity: 4,
        departureQuantity: 3,
      );

      final result = await container
          .read(lotEquipmentItemsProvider('lot-1').notifier)
          .recordReturn(itemId: 'lei-1', quantity: 3);

      expect(result.isSuccess, isTrue);
      expect(
        container
            .read(lotEquipmentItemsProvider('lot-1'))
            .value!
            .first
            .returnQuantity,
        3,
      );
    });

    test('lote finalizado bloqueia alterações', () async {
      await seedItem(status: OperationalLotStatus.finalized);

      final result = await container
          .read(lotEquipmentItemsProvider('lot-1').notifier)
          .recordSeparation(itemId: 'lei-1', quantity: 2);

      expect(result.status, LotEquipmentItemOperationStatus.lotClosed);
    });

    test('lote cancelado bloqueia alterações', () async {
      await seedItem(status: OperationalLotStatus.cancelled);

      final result = await container
          .read(lotEquipmentItemsProvider('lot-1').notifier)
          .recordCheck(itemId: 'lei-1', quantity: 2);

      expect(result.status, LotEquipmentItemOperationStatus.lotClosed);
    });

    test('item inexistente retorna notFound', () async {
      await seedItem();

      final result = await container
          .read(lotEquipmentItemsProvider('lot-1').notifier)
          .recordSeparation(itemId: 'missing', quantity: 1);

      expect(result.status, LotEquipmentItemOperationStatus.notFound);
    });

    test('lote inexistente retorna lotNotFound', () async {
      equipmentItemRepository.insert(
        buildLotEquipmentItem(id: 'lei-1', lotId: 'missing'),
      );

      final result = await container
          .read(lotEquipmentItemsProvider('missing').notifier)
          .recordSeparation(itemId: 'lei-1', quantity: 1);

      expect(result.status, LotEquipmentItemOperationStatus.lotNotFound);
    });

    test('falha de repositório retorna failure', () async {
      await seedItem();
      equipmentItemRepository.shouldFailOnNextOperation = true;

      final result = await container
          .read(lotEquipmentItemsProvider('lot-1').notifier)
          .recordSeparation(itemId: 'lei-1', quantity: 2);

      expect(result.status, LotEquipmentItemOperationStatus.failure);
    });

    test('progresso derivado atualiza após mutação', () async {
      await seedItem(separatedQuantity: 10);

      await container
          .read(lotEquipmentItemsProvider('lot-1').notifier)
          .recordCheck(itemId: 'lei-1', quantity: 10);

      final progress = await container.read(
        operationalLotProgressProvider('lot-1').future,
      );

      expect(progress.equipmentChecked, 1);
      expect(progress.equipmentTotal, 1);
    });
  });
}
