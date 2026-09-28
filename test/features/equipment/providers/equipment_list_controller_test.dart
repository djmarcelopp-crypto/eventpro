import 'package:eventpro/features/equipment/models/equipment_filters.dart';
import 'package:eventpro/features/equipment/models/equipment_status.dart';
import 'package:eventpro/features/equipment/providers/equipment_filters_provider.dart';
import 'package:eventpro/features/equipment/providers/equipment_list_controller.dart';
import 'package:eventpro/features/equipment/providers/equipment_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../equipment_test_helpers.dart';
import '../fakes/equipment_repository_test_overrides.dart';
import '../fakes/fake_equipment_category_repository.dart';
import '../fakes/fake_equipment_repository.dart';

void main() {
  group('computeEquipmentListView', () {
    final state = const EquipmentListUiState();

    test('returns empty view for no items', () {
      const filters = EquipmentFilters.empty;
      final view = computeEquipmentListView(
        items: const [],
        filters: filters,
        state: state,
      );
      expect(view.pageItems, isEmpty);
      expect(view.totalFiltered, 0);
      expect(view.totalPages, 0);
      expect(view.startIndex, 0);
      expect(view.endIndex, 0);
    });

    test('page 1 shows first 50 of 1248 and counter starts at 1', () {
      final items = [
        for (var i = 1; i <= 1248; i++)
          buildTestEquipment(
            id: 'eq-$i',
            name: 'Equipamento ${i.toString().padLeft(4, '0')}',
          ),
      ];
      const filters = EquipmentFilters.empty;
      final view = computeEquipmentListView(
        items: items,
        filters: filters,
        state: state,
      );
      expect(view.pageItems, hasLength(50));
      expect(view.pageItems.first.name, 'Equipamento 0001');
      expect(view.pageItems.last.name, 'Equipamento 0050');
      expect(view.totalFiltered, 1248);
      expect(view.totalPages, 25);
      expect(view.startIndex, 1);
      expect(view.endIndex, 50);
    });

    test('intermediate page shows the correct slice', () {
      final items = [
        for (var i = 1; i <= 1248; i++)
          buildTestEquipment(
            id: 'eq-$i',
            name: 'Equipamento ${i.toString().padLeft(4, '0')}',
          ),
      ];
      const filters = EquipmentFilters.empty;
      final view = computeEquipmentListView(
        items: items,
        filters: filters,
        state: const EquipmentListUiState(page: 2),
      );
      expect(view.pageItems, hasLength(50));
      expect(view.pageItems.first.name, 'Equipamento 0101');
      expect(view.pageItems.last.name, 'Equipamento 0150');
      expect(view.startIndex, 101);
      expect(view.endIndex, 150);
    });

    test('last page shows the remaining items', () {
      final items = [
        for (var i = 1; i <= 1248; i++)
          buildTestEquipment(
            id: 'eq-$i',
            name: 'Equipamento ${i.toString().padLeft(4, '0')}',
          ),
      ];
      const filters = EquipmentFilters.empty;
      final view = computeEquipmentListView(
        items: items,
        filters: filters,
        state: const EquipmentListUiState(page: 24),
      );
      expect(view.pageItems, hasLength(48));
      expect(view.pageItems.first.name, 'Equipamento 1201');
      expect(view.pageItems.last.name, 'Equipamento 1248');
      expect(view.startIndex, 1201);
      expect(view.endIndex, 1248);
    });

    test('filters shrink the pool and reset-aware counter', () {
      final items = [
        buildTestEquipment(
          id: '1',
          name: 'Caixa A',
          status: EquipmentStatus.available,
        ),
        buildTestEquipment(
          id: '2',
          name: 'Microfone',
          status: EquipmentStatus.maintenance,
        ),
        buildTestEquipment(
          id: '3',
          name: 'Caixa C',
          status: EquipmentStatus.available,
        ),
      ];
      const filters = EquipmentFilters(nameQuery: 'caixa');
      final view = computeEquipmentListView(
        items: items,
        filters: filters,
        state: state,
      );
      expect(view.pageItems.map((e) => e.id), ['1', '3']);
      expect(view.totalFiltered, 2);
      expect(view.totalPages, 1);
      expect(view.startIndex, 1);
      expect(view.endIndex, 2);
    });

    test('out-of-range page clamps to an empty page', () {
      final items = [
        for (var i = 1; i <= 60; i++)
          buildTestEquipment(id: 'eq-$i', name: 'Equipamento $i'),
      ];
      const filters = EquipmentFilters.empty;
      final view = computeEquipmentListView(
        items: items,
        filters: filters,
        state: const EquipmentListUiState(page: 9),
      );
      expect(view.pageItems, isEmpty);
      expect(view.totalFiltered, 60);
      expect(view.totalPages, 2);
    });

    test('sort orders by name ascending', () {
      final items = [
        buildTestEquipment(id: '1', name: 'Banana'),
        buildTestEquipment(id: '2', name: 'abacaxi'),
        buildTestEquipment(id: '3', name: 'Caju'),
      ];
      const filters = EquipmentFilters.empty;
      final view = computeEquipmentListView(
        items: items,
        filters: filters,
        state: state,
      );
      expect(view.pageItems.map((e) => e.name), ['abacaxi', 'Banana', 'Caju']);
    });
  });

  group('EquipmentListController', () {
    late ProviderContainer container;

    setUp(() {
      final equipment = [
        for (var i = 1; i <= 120; i++)
          buildTestEquipment(id: 'eq-$i', name: 'Equipamento $i'),
      ];
      container = ProviderContainer(
        overrides: equipmentRepositoryOverrides(
          equipmentRepository: FakeEquipmentRepository(
            initialEquipment: equipment,
          ),
          categoryRepository: FakeEquipmentCategoryRepository(
            initialCategories: [buildTestCategory()],
          ),
        ),
      );
    });

    tearDown(() => container.dispose());

    Future<void> warm() async {
      await container.read(equipmentProvider.future);
    }

    test('nextPage/previousPage move within bounds', () async {
      await warm();
      final notifier = container.read(equipmentListControllerProvider.notifier);

      expect(container.read(equipmentListControllerProvider).page, 0);
      notifier.nextPage();
      expect(container.read(equipmentListControllerProvider).page, 1);
      notifier.previousPage();
      expect(container.read(equipmentListControllerProvider).page, 0);
      // Cannot go before page 0.
      notifier.previousPage();
      expect(container.read(equipmentListControllerProvider).page, 0);
    });

    test('nextPage stops at the last page', () async {
      await warm();
      final notifier = container.read(equipmentListControllerProvider.notifier);

      for (var i = 0; i < 5; i++) {
        notifier.nextPage();
      }
      expect(container.read(equipmentListControllerProvider).page, 2);
      notifier.nextPage();
      expect(container.read(equipmentListControllerProvider).page, 2);
    });

    test('goToPage ignores out-of-range pages', () async {
      await warm();
      final notifier = container.read(equipmentListControllerProvider.notifier);

      notifier.goToPage(10);
      expect(container.read(equipmentListControllerProvider).page, 0);
      notifier.goToPage(-3);
      expect(container.read(equipmentListControllerProvider).page, 0);
      notifier.goToPage(2);
      expect(container.read(equipmentListControllerProvider).page, 2);
      notifier.goToPage(3);
      expect(container.read(equipmentListControllerProvider).page, 2);
    });

    test('changing filters resets the page to 1', () async {
      await warm();
      final notifier = container.read(equipmentListControllerProvider.notifier);
      notifier.nextPage();
      expect(container.read(equipmentListControllerProvider).page, 1);

      container
          .read(equipmentFiltersProvider.notifier)
          .setNameQuery('Equipamento 1');
      await pumpEventQueue();
      expect(container.read(equipmentListControllerProvider).page, 0);
    });

    test('setSort resets the page to 1', () async {
      await warm();
      final notifier = container.read(equipmentListControllerProvider.notifier);
      notifier.nextPage();
      expect(container.read(equipmentListControllerProvider).page, 1);

      notifier.setSort(EquipmentListSort.name);
      expect(container.read(equipmentListControllerProvider).page, 0);
    });
  });
}
