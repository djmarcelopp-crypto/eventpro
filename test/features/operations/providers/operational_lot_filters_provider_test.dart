import 'package:eventpro/features/operations/models/operational_lot_filters.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/operations/providers/filtered_operational_lots_provider.dart';
import 'package:eventpro/features/operations/providers/operational_lot_filters_provider.dart';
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

  Future<void> seedLots() async {
    lotRepository.insert(
      buildOperationalLot(
        id: 'lot-1',
        status: OperationalLotStatus.planned,
        createdAt: DateTime(2026, 1, 1),
      ),
    );
    lotRepository.insert(
      buildOperationalLot(
        id: 'lot-2',
        number: 'LOT-2026-0002',
        status: OperationalLotStatus.preparing,
        createdAt: DateTime(2026, 2, 1),
      ),
    );
    lotRepository.insert(
      buildOperationalLot(
        id: 'lot-3',
        number: 'LOT-2026-0003',
        status: OperationalLotStatus.finalized,
        createdAt: DateTime(2026, 3, 1),
      ),
    );
    await container.read(operationalLotsProvider.notifier).reload();
  }

  group('operationalLotFiltersProvider', () {
    test('inicia sem filtro e permite filtrar por status', () {
      final notifier = container.read(operationalLotFiltersProvider.notifier);

      expect(container.read(operationalLotFiltersProvider).status, isNull);

      notifier.setStatus(OperationalLotStatus.planned);
      expect(
        container.read(operationalLotFiltersProvider).status,
        OperationalLotStatus.planned,
      );

      notifier.setStatus(null);
      expect(container.read(operationalLotFiltersProvider).status, isNull);
    });

    test('clear reseta o filtro', () {
      final notifier = container.read(operationalLotFiltersProvider.notifier);
      notifier.setStatus(OperationalLotStatus.cancelled);

      notifier.clear();

      expect(
        container.read(operationalLotFiltersProvider),
        OperationalLotFilters.empty,
      );
    });
  });

  group('filteredOperationalLotsProvider', () {
    test('sem filtro mantém todos os lotes', () async {
      await seedLots();

      final filtered = container.read(filteredOperationalLotsProvider).value!;

      expect(filtered, hasLength(3));
    });

    test('filtra por status', () async {
      await seedLots();
      container
          .read(operationalLotFiltersProvider.notifier)
          .setStatus(OperationalLotStatus.planned);

      final filtered = container.read(filteredOperationalLotsProvider).value!;

      expect(filtered, hasLength(1));
      expect(filtered.first.id, 'lot-1');
    });

    test('filtro sem correspondências retorna lista vazia', () async {
      await seedLots();
      container
          .read(operationalLotFiltersProvider.notifier)
          .setStatus(OperationalLotStatus.cancelled);

      expect(
        container.read(filteredOperationalLotsProvider).value,
        isEmpty,
      );
    });
  });

  group('operationalLotsCountProvider', () {
    test('conta todos sem filtro', () async {
      await seedLots();

      expect(container.read(operationalLotsCountProvider).value, 3);
    });

    test('conta apenas o status filtrado', () async {
      await seedLots();
      container
          .read(operationalLotFiltersProvider.notifier)
          .setStatus(OperationalLotStatus.preparing);

      expect(container.read(operationalLotsCountProvider).value, 1);
    });
  });
}
