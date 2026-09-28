import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/operations/models/operational_lot_transition_result.dart';
import 'package:eventpro/features/operations/providers/operational_lot_detail_provider.dart';
import 'package:eventpro/features/operations/providers/operational_lots_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_operational_lot_repository.dart';
import '../operations_test_helpers.dart';
import 'operations_provider_overrides.dart';

void main() {
  final fixedNow = DateTime(2026, 8, 1, 12);

  late FakeOperationalLotRepository lotRepository;
  late ProviderContainer container;

  setUp(() async {
    lotRepository = FakeOperationalLotRepository();
    container = ProviderContainer(
      overrides: operationsProviderOverrides(
        lotRepository: lotRepository,
        clock: () => fixedNow,
      ),
    );
    await container.read(operationalLotsProvider.future);
  });

  tearDown(() => container.dispose());

  Future<void> seedLot({
    String id = 'lot-1',
    OperationalLotStatus status = OperationalLotStatus.planned,
  }) async {
    lotRepository.insert(buildOperationalLot(id: id, status: status));
    await container.read(operationalLotsProvider.notifier).reload();
  }

  group('OperationalLotDetailNotifier', () {
    test('carrega o detalhe do lote', () async {
      await seedLot();

      final lot = await container.read(
        operationalLotDetailProvider('lot-1').future,
      );

      expect(lot.id, 'lot-1');
      expect(lot.number, 'LOT-2026-0001');
    });

    test('lote inexistente gera estado de erro', () async {
      final fresh = ProviderContainer(
        overrides: operationsProviderOverrides(
          lotRepository: lotRepository,
          clock: () => fixedNow,
        ),
      );
      addTearDown(fresh.dispose);

      await expectLater(
        fresh.read(operationalLotDetailProvider('missing').future),
        throwsA(isA<StateError>()),
      );
      expect(
        fresh.read(operationalLotDetailProvider('missing')).hasError,
        isTrue,
      );
    });

    test('mudança de status no detalhe atualiza o estado e a lista', () async {
      await seedLot();
      final notifier = container.read(
        operationalLotDetailProvider('lot-1').notifier,
      );

      final result = await notifier.transition(OperationalLotStatus.preparing);

      expect(result.isSuccess, isTrue);
      expect(
        container.read(operationalLotDetailProvider('lot-1')).value!.status,
        OperationalLotStatus.preparing,
      );
      final lots = container.read(operationalLotsProvider).value!;
      expect(lots.first.status, OperationalLotStatus.preparing);
    });

    test('transição inválida mantém o detalhe inalterado', () async {
      await seedLot();
      final notifier = container.read(
        operationalLotDetailProvider('lot-1').notifier,
      );

      final result = await notifier.transition(OperationalLotStatus.ready);

      expect(result.status, OperationalLotTransitionStatus.invalidTransition);
      expect(
        container.read(operationalLotDetailProvider('lot-1')).value!.status,
        OperationalLotStatus.planned,
      );
    });

    test('cancelamento no detalhe atualiza o estado e a lista', () async {
      await seedLot();
      final notifier = container.read(
        operationalLotDetailProvider('lot-1').notifier,
      );

      final result = await notifier.cancel();

      expect(result.isSuccess, isTrue);
      expect(
        container.read(operationalLotDetailProvider('lot-1')).value!.status,
        OperationalLotStatus.cancelled,
      );
      expect(
        container
            .read(operationalLotDetailProvider('lot-1'))
            .value!
            .cancelledAt,
        fixedNow,
      );
      final lots = container.read(operationalLotsProvider).value!;
      expect(lots.first.status, OperationalLotStatus.cancelled);
    });

    test('reload recarrega o detalhe', () async {
      await seedLot();

      lotRepository.update(
        buildOperationalLot(
          id: 'lot-1',
          status: OperationalLotStatus.preparing,
        ),
      );

      await container
          .read(operationalLotDetailProvider('lot-1').notifier)
          .reload();

      expect(
        container.read(operationalLotDetailProvider('lot-1')).value!.status,
        OperationalLotStatus.preparing,
      );
    });
  });
}
