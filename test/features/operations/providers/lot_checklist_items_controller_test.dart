import 'package:eventpro/features/operations/models/lot_checklist_operation_result.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/operations/providers/lot_checklist_items_controller.dart';
import 'package:eventpro/features/operations/providers/operational_lot_progress_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_lot_checklist_item_repository.dart';
import '../fakes/fake_operational_lot_repository.dart';
import '../operations_test_helpers.dart';
import 'operations_provider_overrides.dart';

void main() {
  final fixedNow = DateTime(2026, 8, 1, 12);

  late FakeOperationalLotRepository lotRepository;
  late FakeLotChecklistItemRepository checklistItemRepository;
  late ProviderContainer container;

  setUp(() {
    lotRepository = FakeOperationalLotRepository();
    checklistItemRepository = FakeLotChecklistItemRepository();
    container = ProviderContainer(
      overrides: operationsProviderOverrides(
        lotRepository: lotRepository,
        checklistItemRepository: checklistItemRepository,
        clock: () => fixedNow,
      ),
    );
  });

  tearDown(() => container.dispose());

  Future<void> seedItem({
    String lotId = 'lot-1',
    String itemId = 'lci-1',
    OperationalLotStatus status = OperationalLotStatus.preparing,
    bool isDone = false,
  }) async {
    lotRepository.insert(buildOperationalLot(id: lotId, status: status));
    checklistItemRepository.insert(
      buildLotChecklistItem(id: itemId, lotId: lotId, isDone: isDone),
    );
    await container.read(lotChecklistItemsProvider(lotId).future);
  }

  group('LotChecklistItemsNotifier — carregamento', () {
    test('carrega o checklist do lote', () async {
      await seedItem();

      final items = container.read(lotChecklistItemsProvider('lot-1')).value!;

      expect(items, hasLength(1));
      expect(items.first.title, 'Documentação do evento conferida');
    });

    test('lote sem checklist retorna lista vazia', () async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));

      final items = await container.read(
        lotChecklistItemsProvider('lot-1').future,
      );

      expect(items, isEmpty);
    });
  });

  group('LotChecklistItemsNotifier — marcar/desmarcar', () {
    test('markDone conclui o item com completedAt do relógio', () async {
      await seedItem();

      final result = await container
          .read(lotChecklistItemsProvider('lot-1').notifier)
          .markDone(itemId: 'lci-1');

      expect(result.isSuccess, isTrue);
      final item = container
          .read(lotChecklistItemsProvider('lot-1'))
          .value!
          .first;
      expect(item.isDone, isTrue);
      expect(item.completedAt, fixedNow);
      expect((await checklistItemRepository.findById('lci-1'))!.isDone, isTrue);
    });

    test('markDone aceita completedAt informado', () async {
      await seedItem();
      final completedAt = DateTime(2026, 8, 1, 9);

      await container
          .read(lotChecklistItemsProvider('lot-1').notifier)
          .markDone(itemId: 'lci-1', completedAt: completedAt);

      final item = container
          .read(lotChecklistItemsProvider('lot-1'))
          .value!
          .first;
      expect(item.completedAt, completedAt);
    });

    test('markUndone reverte a conclusão', () async {
      await seedItem(isDone: true);

      final result = await container
          .read(lotChecklistItemsProvider('lot-1').notifier)
          .markUndone(itemId: 'lci-1');

      expect(result.isSuccess, isTrue);
      final item = container
          .read(lotChecklistItemsProvider('lot-1'))
          .value!
          .first;
      expect(item.isDone, isFalse);
      expect(item.completedAt, isNull);
    });

    test('item inexistente retorna notFound', () async {
      await seedItem();

      final result = await container
          .read(lotChecklistItemsProvider('lot-1').notifier)
          .markDone(itemId: 'missing');

      expect(result.status, LotChecklistOperationStatus.notFound);
    });

    test('lote inexistente retorna lotNotFound', () async {
      checklistItemRepository.insert(
        buildLotChecklistItem(id: 'lci-1', lotId: 'missing'),
      );

      final result = await container
          .read(lotChecklistItemsProvider('missing').notifier)
          .markDone(itemId: 'lci-1');

      expect(result.status, LotChecklistOperationStatus.lotNotFound);
    });

    test('lote finalizado bloqueia marcação', () async {
      await seedItem(status: OperationalLotStatus.finalized);

      final result = await container
          .read(lotChecklistItemsProvider('lot-1').notifier)
          .markDone(itemId: 'lci-1');

      expect(result.status, LotChecklistOperationStatus.lotClosed);
    });

    test('lote cancelado bloqueia desmarcação', () async {
      await seedItem(status: OperationalLotStatus.cancelled, isDone: true);

      final result = await container
          .read(lotChecklistItemsProvider('lot-1').notifier)
          .markUndone(itemId: 'lci-1');

      expect(result.status, LotChecklistOperationStatus.lotClosed);
    });

    test('falha de repositório retorna failure', () async {
      await seedItem();
      checklistItemRepository.shouldFailOnNextOperation = true;

      final result = await container
          .read(lotChecklistItemsProvider('lot-1').notifier)
          .markDone(itemId: 'lci-1');

      expect(result.status, LotChecklistOperationStatus.failure);
    });

    test('progresso do checklist atualiza após marcar', () async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));
      checklistItemRepository.insert(
        buildLotChecklistItem(id: 'lci-1', lotId: 'lot-1'),
      );
      checklistItemRepository.insert(
        buildLotChecklistItem(id: 'lci-2', lotId: 'lot-1', isDone: true),
      );
      await container.read(lotChecklistItemsProvider('lot-1').future);

      await container
          .read(lotChecklistItemsProvider('lot-1').notifier)
          .markDone(itemId: 'lci-1');

      final progress = await container.read(
        operationalLotProgressProvider('lot-1').future,
      );

      expect(progress.checklistDone, 2);
      expect(progress.checklistTotal, 2);
    });
  });
}
