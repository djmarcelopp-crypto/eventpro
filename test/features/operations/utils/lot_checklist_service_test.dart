import 'package:eventpro/features/operations/models/lot_checklist_operation_result.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/operations/utils/lot_checklist_item_validator.dart';
import 'package:eventpro/features/operations/utils/lot_checklist_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_lot_checklist_item_repository.dart';
import '../fakes/fake_operational_lot_repository.dart';
import '../operations_test_helpers.dart';

void main() {
  final fixedNow = DateTime(2026, 8, 1, 12);

  late FakeOperationalLotRepository lotRepository;
  late FakeLotChecklistItemRepository itemRepository;

  LotChecklistService buildService({DateTime? now}) {
    return LotChecklistService(
      itemRepository: itemRepository,
      lotRepository: lotRepository,
      clock: () => now ?? fixedNow,
    );
  }

  Future<void> seed({
    OperationalLotStatus status = OperationalLotStatus.planned,
    bool isDone = false,
    DateTime? completedAt,
  }) async {
    await lotRepository.insert(buildOperationalLot(status: status));
    await itemRepository.insert(
      buildLotChecklistItem(isDone: isDone, completedAt: completedAt),
    );
  }

  setUp(() {
    lotRepository = FakeOperationalLotRepository();
    itemRepository = FakeLotChecklistItemRepository();
  });

  group('markDone', () {
    test('marks an item as done with completedAt and persists', () async {
      await seed();

      final result = await buildService().markDone(
        itemId: 'lci-1',
        completedAt: fixedNow,
      );

      expect(result.status, LotChecklistOperationStatus.success);
      expect(result.item!.isDone, isTrue);
      expect(result.item!.completedAt, fixedNow);

      final persisted = await itemRepository.findById('lci-1');
      expect(persisted!.isDone, isTrue);
      expect(persisted.completedAt, fixedNow);
    });

    test('keeps an explicit completedAt', () async {
      await seed();

      final result = await buildService().markDone(
        itemId: 'lci-1',
        completedAt: DateTime(2026, 7, 1, 9),
      );

      expect(result.item!.completedAt, DateTime(2026, 7, 1, 9));
    });

    test('defaults completedAt to the clock when omitted', () async {
      await seed();

      final result = await buildService().markDone(itemId: 'lci-1');

      expect(result.item!.completedAt, fixedNow);
    });

    test('returns validationFailed when the item is invalid', () async {
      await itemRepository.insert(
        buildLotChecklistItem(title: '', sortOrder: 0),
      );
      await lotRepository.insert(buildOperationalLot());

      final result = await buildService().markDone(itemId: 'lci-1');

      expect(result.status, LotChecklistOperationStatus.validationFailed);
      expect(
        result.errors,
        contains(LotChecklistItemValidator.titleRequiredError),
      );
      expect((await itemRepository.findById('lci-1'))!.isDone, isFalse);
    });
  });

  group('markUndone', () {
    test('reverts an item to not-done and clears completedAt', () async {
      await seed(isDone: true, completedAt: fixedNow);

      final result = await buildService().markUndone(itemId: 'lci-1');

      expect(result.status, LotChecklistOperationStatus.success);
      expect(result.item!.isDone, isFalse);
      expect(result.item!.completedAt, isNull);

      final persisted = await itemRepository.findById('lci-1');
      expect(persisted!.isDone, isFalse);
      expect(persisted.completedAt, isNull);
    });
  });

  group('guards', () {
    test('blocks marking done on a finalized lot', () async {
      await seed(status: OperationalLotStatus.finalized);

      final result = await buildService().markDone(itemId: 'lci-1');

      expect(result.status, LotChecklistOperationStatus.lotClosed);
      expect(result.message, LotChecklistOperationResult.lotClosedError);
    });

    test('blocks marking undone on a finalized lot', () async {
      await seed(
        status: OperationalLotStatus.finalized,
        isDone: true,
        completedAt: fixedNow,
      );

      final result = await buildService().markUndone(itemId: 'lci-1');

      expect(result.status, LotChecklistOperationStatus.lotClosed);
    });

    test('blocks changes on a cancelled lot', () async {
      await seed(status: OperationalLotStatus.cancelled);

      final result = await buildService().markDone(itemId: 'lci-1');

      expect(result.status, LotChecklistOperationStatus.lotClosed);
    });

    test('returns notFound for an unknown item', () async {
      await seed();

      final result = await buildService().markDone(itemId: 'missing');

      expect(result.status, LotChecklistOperationStatus.notFound);
    });

    test('returns lotNotFound when the item lot is missing', () async {
      await itemRepository.insert(
        buildLotChecklistItem(lotId: 'missing-lot'),
      );

      final result = await buildService().markDone(itemId: 'lci-1');

      expect(result.status, LotChecklistOperationStatus.lotNotFound);
    });

    test('returns failure when persistence throws', () async {
      await seed();
      itemRepository.shouldFailOnNextOperation = true;

      final result = await buildService().markDone(itemId: 'lci-1');

      expect(result.status, LotChecklistOperationStatus.failure);
    });
  });
}
