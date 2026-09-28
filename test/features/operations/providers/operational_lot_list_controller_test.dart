import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/operations/providers/operational_lot_filters_provider.dart';
import 'package:eventpro/features/operations/providers/operational_lot_list_controller.dart';
import 'package:eventpro/features/operations/providers/operational_lot_list_view_provider.dart';
import 'package:eventpro/features/operations/providers/operational_lots_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_operational_lot_repository.dart';
import '../operations_test_helpers.dart';
import 'operations_provider_overrides.dart';

void main() {
  late FakeOperationalLotRepository lotRepository;
  late ProviderContainer container;

  setUp(() {
    lotRepository = FakeOperationalLotRepository();
    container = ProviderContainer(
      overrides: operationsProviderOverrides(
        lotRepository: lotRepository,
        clock: () => DateTime(2026, 8, 1, 12),
      ),
    );
  });

  tearDown(() => container.dispose());

  Future<void> seedLots(int count) async {
    for (var index = 0; index < count; index++) {
      lotRepository.insert(
        buildOperationalLot(
          id: 'lot-$index',
          number: 'LOT-2026-${(index + 1).toString().padLeft(4, '0')}',
          createdAt: DateTime(2026, 1, 1).add(Duration(minutes: index)),
        ),
      );
    }
    await container.read(operationalLotsProvider.notifier).reload();
  }

  group('operationalLotListControllerProvider', () {
    test('inicia na primeira página', () {
      expect(container.read(operationalLotListControllerProvider).page, 0);
    });

    test('nextPage avança e previousPage retrocede', () async {
      await seedLots(OperationalLotListUiState.pageSize + 5);
      final notifier = container.read(
        operationalLotListControllerProvider.notifier,
      );

      notifier.nextPage();
      expect(container.read(operationalLotListControllerProvider).page, 1);

      notifier.previousPage();
      expect(container.read(operationalLotListControllerProvider).page, 0);
    });

    test('nextPage respeita o limite de páginas', () async {
      await seedLots(3);
      final notifier = container.read(
        operationalLotListControllerProvider.notifier,
      );

      notifier.nextPage();
      expect(container.read(operationalLotListControllerProvider).page, 0);
    });

    test('mudança de filtro reseta a página', () async {
      await seedLots(OperationalLotListUiState.pageSize + 5);
      container.read(operationalLotListControllerProvider.notifier).nextPage();
      expect(container.read(operationalLotListControllerProvider).page, 1);

      container
          .read(operationalLotFiltersProvider.notifier)
          .setStatus(OperationalLotStatus.planned);

      expect(container.read(operationalLotListControllerProvider).page, 0);
    });
  });

  group('operationalLotListViewProvider', () {
    test('pagina os lotes com metadados de contagem', () async {
      await seedLots(45);

      final firstPage = container.read(operationalLotListViewProvider).value!;
      expect(
        firstPage.pageItems,
        hasLength(OperationalLotListUiState.pageSize),
      );
      expect(firstPage.totalFiltered, 45);
      expect(firstPage.totalPages, 3);
      expect(firstPage.startIndex, 1);
      expect(firstPage.endIndex, 20);

      container.read(operationalLotListControllerProvider.notifier).nextPage();
      final secondPage = container.read(operationalLotListViewProvider).value!;
      expect(secondPage.pageItems, hasLength(20));
      expect(secondPage.startIndex, 21);
      expect(secondPage.endIndex, 40);

      container.read(operationalLotListControllerProvider.notifier).nextPage();
      final thirdPage = container.read(operationalLotListViewProvider).value!;
      expect(thirdPage.pageItems, hasLength(5));
      expect(thirdPage.startIndex, 41);
      expect(thirdPage.endIndex, 45);
    });

    test('view considera o filtro de status para paginar', () async {
      await seedLots(10);
      container
          .read(operationalLotFiltersProvider.notifier)
          .setStatus(OperationalLotStatus.planned);

      final view = container.read(operationalLotListViewProvider).value!;
      expect(view.totalFiltered, 10);
      expect(
        view.pageItems.every(
          (lot) => lot.status == OperationalLotStatus.planned,
        ),
        isTrue,
      );
    });
  });
}
