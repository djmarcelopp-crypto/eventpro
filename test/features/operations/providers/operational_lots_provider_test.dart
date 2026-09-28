import 'package:eventpro/features/operations/models/operational_lot_creation_result.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/operations/models/operational_lot_transition_result.dart';
import 'package:eventpro/features/operations/providers/operational_lots_provider.dart';
import 'package:eventpro/features/operations/utils/operational_lot_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../equipment/fakes/fake_equipment_repository.dart';
import '../../equipment/fakes/fake_quote_equipment_repository.dart';
import '../../logistics/fakes/fake_quote_vehicle_repository.dart';
import '../../logistics/fakes/fake_vehicle_repository.dart';
import '../../quotes/fakes/fake_quote_repository.dart';
import '../../team/fakes/fake_quote_team_repository.dart';
import '../../team/fakes/fake_team_member_repository.dart';
import '../../team/fakes/fake_team_role_repository.dart';
import '../fakes/fake_operational_lot_repository.dart';
import '../operations_test_helpers.dart';
import 'operations_provider_overrides.dart';
import 'operations_provider_test_helpers.dart';

void main() {
  final fixedNow = DateTime(2026, 8, 1, 12);

  late FakeOperationalLotRepository lotRepository;
  late FakeQuoteRepository quoteRepository;
  late FakeQuoteEquipmentRepository quoteEquipmentRepository;
  late FakeEquipmentRepository equipmentRepository;
  late FakeQuoteTeamRepository quoteTeamRepository;
  late FakeTeamMemberRepository teamMemberRepository;
  late FakeTeamRoleRepository teamRoleRepository;
  late FakeQuoteVehicleRepository quoteVehicleRepository;
  late FakeVehicleRepository vehicleRepository;
  late ProviderContainer container;

  setUp(() async {
    lotRepository = FakeOperationalLotRepository();
    quoteRepository = FakeQuoteRepository();
    quoteEquipmentRepository = FakeQuoteEquipmentRepository();
    equipmentRepository = FakeEquipmentRepository();
    quoteTeamRepository = FakeQuoteTeamRepository();
    teamMemberRepository = FakeTeamMemberRepository();
    teamRoleRepository = FakeTeamRoleRepository();
    quoteVehicleRepository = FakeQuoteVehicleRepository();
    vehicleRepository = FakeVehicleRepository();

    container = ProviderContainer(
      overrides: operationsProviderOverrides(
        lotRepository: lotRepository,
        quoteRepository: quoteRepository,
        quoteEquipmentRepository: quoteEquipmentRepository,
        equipmentRepository: equipmentRepository,
        quoteTeamRepository: quoteTeamRepository,
        memberRepository: teamMemberRepository,
        teamRoleRepository: teamRoleRepository,
        quoteVehicleRepository: quoteVehicleRepository,
        vehicleRepository: vehicleRepository,
        clock: () => fixedNow,
      ),
    );
    await container.read(operationalLotsProvider.future);
  });

  tearDown(() => container.dispose());

  Future<void> seedApprovedQuote() async {
    container.dispose();
    quoteRepository = FakeQuoteRepository(
      initialQuotes: [buildApprovedQuote()],
    );
    container = ProviderContainer(
      overrides: operationsProviderOverrides(
        lotRepository: lotRepository,
        quoteRepository: quoteRepository,
        quoteEquipmentRepository: quoteEquipmentRepository,
        equipmentRepository: equipmentRepository,
        quoteTeamRepository: quoteTeamRepository,
        memberRepository: teamMemberRepository,
        teamRoleRepository: teamRoleRepository,
        quoteVehicleRepository: quoteVehicleRepository,
        vehicleRepository: vehicleRepository,
        clock: () => fixedNow,
      ),
    );
    await seedFullQuoteRepositories(
      quoteEquipmentRepository: quoteEquipmentRepository,
      equipmentRepository: equipmentRepository,
      quoteTeamRepository: quoteTeamRepository,
      teamMemberRepository: teamMemberRepository,
      teamRoleRepository: teamRoleRepository,
      quoteVehicleRepository: quoteVehicleRepository,
      vehicleRepository: vehicleRepository,
    );
    await container.read(operationalLotsProvider.future);
  }

  group('OperationalLotsNotifier', () {
    test('carrega a listagem de lotes', () async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));
      lotRepository.insert(
        buildOperationalLot(id: 'lot-2', number: 'LOT-2026-0002'),
      );
      await container.read(operationalLotsProvider.notifier).reload();

      final result = container.read(operationalLotsProvider).value!;

      expect(result, hasLength(2));
      expect(result.map((lot) => lot.id), containsAll(['lot-1', 'lot-2']));
    });

    test('estado vazio retorna lista vazia', () async {
      final result = container.read(operationalLotsProvider);
      expect(result.value, isEmpty);
    });

    test('estado de loading durante o carregamento', () async {
      final fresh = ProviderContainer(
        overrides: operationsProviderOverrides(
          lotRepository: lotRepository,
          quoteRepository: quoteRepository,
          quoteEquipmentRepository: quoteEquipmentRepository,
          equipmentRepository: equipmentRepository,
          quoteTeamRepository: quoteTeamRepository,
          memberRepository: teamMemberRepository,
          teamRoleRepository: teamRoleRepository,
          quoteVehicleRepository: quoteVehicleRepository,
          vehicleRepository: vehicleRepository,
          clock: () => fixedNow,
        ),
      );
      addTearDown(fresh.dispose);

      expect(fresh.read(operationalLotsProvider).isLoading, isTrue);
      await fresh.read(operationalLotsProvider.future);
      expect(fresh.read(operationalLotsProvider).isLoading, isFalse);
    });

    test('estado de erro propaga falha de leitura', () async {
      lotRepository.shouldFailOnNextListAll = true;

      final fresh = ProviderContainer(
        overrides: operationsProviderOverrides(
          lotRepository: lotRepository,
          quoteRepository: quoteRepository,
          quoteEquipmentRepository: quoteEquipmentRepository,
          equipmentRepository: equipmentRepository,
          quoteTeamRepository: quoteTeamRepository,
          memberRepository: teamMemberRepository,
          teamRoleRepository: teamRoleRepository,
          quoteVehicleRepository: quoteVehicleRepository,
          vehicleRepository: vehicleRepository,
          clock: () => fixedNow,
        ),
      );
      addTearDown(fresh.dispose);

      await expectLater(
        fresh.read(operationalLotsProvider.future),
        throwsA(isA<StateError>()),
      );
      expect(fresh.read(operationalLotsProvider).hasError, isTrue);
    });

    test(
      'criação a partir de Quote aprovado adiciona o lote à lista',
      () async {
        await seedApprovedQuote();

        final result = await container
            .read(operationalLotsProvider.notifier)
            .createFromQuote(quoteId: 'quote-1');

        expect(result.isSuccess, isTrue);
        expect(result.status, OperationalLotCreationStatus.success);
        final lots = container.read(operationalLotsProvider).value!;
        expect(lots, hasLength(1));
        expect(lots.first.quoteId, 'quote-1');
        expect(lots.first.number, 'LOT-2026-0001');
        expect(lots.first.status, OperationalLotStatus.planned);
      },
    );

    test('rejeita Quote não aprovado', () async {
      container.dispose();
      quoteRepository = FakeQuoteRepository(initialQuotes: [buildDraftQuote()]);
      container = ProviderContainer(
        overrides: operationsProviderOverrides(
          lotRepository: lotRepository,
          quoteRepository: quoteRepository,
          quoteEquipmentRepository: quoteEquipmentRepository,
          equipmentRepository: equipmentRepository,
          quoteTeamRepository: quoteTeamRepository,
          memberRepository: teamMemberRepository,
          teamRoleRepository: teamRoleRepository,
          quoteVehicleRepository: quoteVehicleRepository,
          vehicleRepository: vehicleRepository,
          clock: () => fixedNow,
        ),
      );
      await container.read(operationalLotsProvider.future);

      final result = await container
          .read(operationalLotsProvider.notifier)
          .createFromQuote(quoteId: 'quote-1');

      expect(result.isSuccess, isFalse);
      expect(result.status, OperationalLotCreationStatus.validationFailed);
      expect(
        result.errors,
        contains(OperationalLotService.quoteNotApprovedError),
      );
      expect(container.read(operationalLotsProvider).value, isEmpty);
    });

    test('mudança de status atualiza a lista', () async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));
      await container.read(operationalLotsProvider.notifier).reload();

      final result = await container
          .read(operationalLotsProvider.notifier)
          .transition(id: 'lot-1', to: OperationalLotStatus.preparing);

      expect(result.isSuccess, isTrue);
      final lots = container.read(operationalLotsProvider).value!;
      expect(lots.first.status, OperationalLotStatus.preparing);
    });

    test('transição inválida não altera a lista', () async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));
      await container.read(operationalLotsProvider.notifier).reload();

      final result = await container
          .read(operationalLotsProvider.notifier)
          .transition(id: 'lot-1', to: OperationalLotStatus.ready);

      expect(result.status, OperationalLotTransitionStatus.invalidTransition);
      final lots = container.read(operationalLotsProvider).value!;
      expect(lots.first.status, OperationalLotStatus.planned);
    });

    test('cancelamento atualiza a lista', () async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));
      await container.read(operationalLotsProvider.notifier).reload();

      final result = await container
          .read(operationalLotsProvider.notifier)
          .cancel('lot-1');

      expect(result.isSuccess, isTrue);
      final lots = container.read(operationalLotsProvider).value!;
      expect(lots.first.status, OperationalLotStatus.cancelled);
      expect(lots.first.cancelledAt, fixedNow);
    });

    test('reload recarrega e mantém dados frescos', () async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));
      await container.read(operationalLotsProvider.future);

      lotRepository.insert(
        buildOperationalLot(id: 'lot-2', number: 'LOT-2026-0002'),
      );

      await container.read(operationalLotsProvider.notifier).reload();

      final lots = container.read(operationalLotsProvider).value!;
      expect(lots, hasLength(2));
    });

    test('findById localiza lote carregado', () async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));
      await container.read(operationalLotsProvider.notifier).reload();

      final found = container
          .read(operationalLotsProvider.notifier)
          .findById('lot-1');
      expect(found, isNotNull);
      expect(found!.id, 'lot-1');
      expect(
        container.read(operationalLotsProvider.notifier).findById('missing'),
        isNull,
      );
    });

    test('upsert substitui ou insere o lote na lista', () async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));
      await container.read(operationalLotsProvider.notifier).reload();

      container
          .read(operationalLotsProvider.notifier)
          .upsert(
            buildOperationalLot(
              id: 'lot-1',
              status: OperationalLotStatus.ready,
            ),
          );

      final lots = container.read(operationalLotsProvider).value!;
      expect(lots.first.status, OperationalLotStatus.ready);

      container
          .read(operationalLotsProvider.notifier)
          .upsert(buildOperationalLot(id: 'lot-9', number: 'LOT-2026-0009'));

      expect(container.read(operationalLotsProvider).value, hasLength(2));
    });
  });
}
