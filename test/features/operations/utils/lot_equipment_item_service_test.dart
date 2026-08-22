import 'package:eventpro/features/operations/models/lot_equipment_item_operation_result.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/operations/utils/lot_equipment_item_service.dart';
import 'package:eventpro/features/operations/utils/lot_equipment_item_validator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_lot_equipment_item_repository.dart';
import '../fakes/fake_operational_lot_repository.dart';
import '../operations_test_helpers.dart';

void main() {
  final fixedNow = DateTime(2026, 8, 1, 12);

  late FakeOperationalLotRepository lotRepository;
  late FakeLotEquipmentItemRepository itemRepository;

  LotEquipmentItemService buildService({DateTime? now}) {
    return LotEquipmentItemService(
      itemRepository: itemRepository,
      lotRepository: lotRepository,
      clock: () => now ?? fixedNow,
    );
  }

  Future<void> seed({
    OperationalLotStatus status = OperationalLotStatus.planned,
    int plannedQuantity = 10,
  }) async {
    await lotRepository.insert(buildOperationalLot(status: status));
    await itemRepository.insert(
      buildLotEquipmentItem(plannedQuantity: plannedQuantity),
    );
  }

  setUp(() {
    lotRepository = FakeOperationalLotRepository();
    itemRepository = FakeLotEquipmentItemRepository();
  });

  group('recordSeparation', () {
    test('records a valid separation and persists it', () async {
      await seed();

      final result = await buildService().recordSeparation(
        itemId: 'lei-1',
        quantity: 10,
        now: fixedNow,
      );

      expect(result.status, LotEquipmentItemOperationStatus.success);
      expect(result.item!.separatedQuantity, 10);
      expect(result.item!.updatedAt, fixedNow);

      final persisted = await itemRepository.findById('lei-1');
      expect(persisted!.separatedQuantity, 10);
    });

    test('rejects separation above the planned quantity', () async {
      await seed();

      final result = await buildService().recordSeparation(
        itemId: 'lei-1',
        quantity: 11,
      );

      expect(result.status, LotEquipmentItemOperationStatus.validationFailed);
      expect(
        result.errors,
        contains(LotEquipmentItemValidator.separatedExceedsPlannedError),
      );
      expect((await itemRepository.findById('lei-1'))!.separatedQuantity, 0);
    });
  });

  group('recordCheck', () {
    test('records a valid check after separation', () async {
      await seed();

      final service = buildService();
      await service.recordSeparation(itemId: 'lei-1', quantity: 10);

      final result = await service.recordCheck(
        itemId: 'lei-1',
        quantity: 10,
      );

      expect(result.status, LotEquipmentItemOperationStatus.success);
      expect(result.item!.checkedQuantity, 10);
    });

    test('rejects check above the separated quantity', () async {
      await seed();

      final service = buildService();
      await service.recordSeparation(itemId: 'lei-1', quantity: 5);

      final result = await service.recordCheck(
        itemId: 'lei-1',
        quantity: 6,
      );

      expect(result.status, LotEquipmentItemOperationStatus.validationFailed);
      expect(
        result.errors,
        contains(LotEquipmentItemValidator.checkedExceedsSeparatedError),
      );
      expect((await itemRepository.findById('lei-1'))!.checkedQuantity, 0);
    });
  });

  group('recordDeparture', () {
    test('records a valid departure after check', () async {
      await seed();

      final service = buildService();
      await service.recordSeparation(itemId: 'lei-1', quantity: 10);
      await service.recordCheck(itemId: 'lei-1', quantity: 10);

      final result = await service.recordDeparture(
        itemId: 'lei-1',
        quantity: 8,
      );

      expect(result.status, LotEquipmentItemOperationStatus.success);
      expect(result.item!.departureQuantity, 8);
    });

    test('rejects departure above the checked quantity', () async {
      await seed();

      final service = buildService();
      await service.recordSeparation(itemId: 'lei-1', quantity: 10);
      await service.recordCheck(itemId: 'lei-1', quantity: 5);

      final result = await service.recordDeparture(
        itemId: 'lei-1',
        quantity: 6,
      );

      expect(result.status, LotEquipmentItemOperationStatus.validationFailed);
      expect(
        result.errors,
        contains(LotEquipmentItemValidator.departureExceedsCheckedError),
      );
      expect((await itemRepository.findById('lei-1'))!.departureQuantity, 0);
    });
  });

  group('recordReturn', () {
    test('records a valid return after departure', () async {
      await seed();

      final service = buildService();
      await service.recordSeparation(itemId: 'lei-1', quantity: 10);
      await service.recordCheck(itemId: 'lei-1', quantity: 10);
      await service.recordDeparture(itemId: 'lei-1', quantity: 8);

      final result = await service.recordReturn(
        itemId: 'lei-1',
        quantity: 8,
      );

      expect(result.status, LotEquipmentItemOperationStatus.success);
      expect(result.item!.returnQuantity, 8);
    });

    test('rejects return above the departed quantity', () async {
      await seed();

      final service = buildService();
      await service.recordSeparation(itemId: 'lei-1', quantity: 10);
      await service.recordCheck(itemId: 'lei-1', quantity: 10);
      await service.recordDeparture(itemId: 'lei-1', quantity: 8);

      final result = await service.recordReturn(
        itemId: 'lei-1',
        quantity: 9,
      );

      expect(result.status, LotEquipmentItemOperationStatus.validationFailed);
      expect(
        result.errors,
        contains(LotEquipmentItemValidator.returnExceedsDepartureError),
      );
      expect((await itemRepository.findById('lei-1'))!.returnQuantity, 0);
    });
  });

  group('guards', () {
    test('rejects negative quantities', () async {
      await seed();

      final result = await buildService().recordSeparation(
        itemId: 'lei-1',
        quantity: -1,
      );

      expect(result.status, LotEquipmentItemOperationStatus.validationFailed);
      expect(
        result.errors,
        contains(LotEquipmentItemValidator.negativeQuantityError),
      );
    });

    test('blocks changes on a finalized lot', () async {
      await seed(status: OperationalLotStatus.finalized);

      final result = await buildService().recordSeparation(
        itemId: 'lei-1',
        quantity: 5,
      );

      expect(result.status, LotEquipmentItemOperationStatus.lotClosed);
      expect(result.message, LotEquipmentItemOperationResult.lotClosedError);
    });

    test('blocks changes on a cancelled lot', () async {
      await seed(status: OperationalLotStatus.cancelled);

      final result = await buildService().recordCheck(
        itemId: 'lei-1',
        quantity: 5,
      );

      expect(result.status, LotEquipmentItemOperationStatus.lotClosed);
    });

    test('returns notFound for an unknown item', () async {
      await seed();

      final result = await buildService().recordSeparation(
        itemId: 'missing',
        quantity: 5,
      );

      expect(result.status, LotEquipmentItemOperationStatus.notFound);
    });

    test('returns lotNotFound when the item lot is missing', () async {
      await itemRepository.insert(
        buildLotEquipmentItem(lotId: 'missing-lot'),
      );

      final result = await buildService().recordSeparation(
        itemId: 'lei-1',
        quantity: 5,
      );

      expect(result.status, LotEquipmentItemOperationStatus.lotNotFound);
    });

    test('returns failure when persistence throws', () async {
      await seed();
      itemRepository.shouldFailOnNextOperation = true;

      final result = await buildService().recordSeparation(
        itemId: 'lei-1',
        quantity: 5,
      );

      expect(result.status, LotEquipmentItemOperationStatus.failure);
    });

    test('uses the clock for updatedAt when now is omitted', () async {
      await seed();

      final result = await buildService().recordSeparation(
        itemId: 'lei-1',
        quantity: 5,
      );

      expect(result.item!.updatedAt, fixedNow);
    });
  });
}
