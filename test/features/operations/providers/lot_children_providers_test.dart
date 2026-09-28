import 'package:eventpro/features/operations/providers/lot_checklist_items_controller.dart';
import 'package:eventpro/features/operations/providers/lot_children_providers.dart';
import 'package:eventpro/features/operations/providers/lot_equipment_items_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_lot_checklist_item_repository.dart';
import '../fakes/fake_lot_equipment_item_repository.dart';
import '../fakes/fake_lot_team_member_repository.dart';
import '../fakes/fake_lot_vehicle_repository.dart';
import '../operations_test_helpers.dart';
import 'operations_provider_overrides.dart';

void main() {
  late FakeLotEquipmentItemRepository equipmentItemRepository;
  late FakeLotTeamMemberRepository teamMemberRepository;
  late FakeLotVehicleRepository lotVehicleRepository;
  late FakeLotChecklistItemRepository checklistItemRepository;
  late ProviderContainer container;

  setUp(() {
    equipmentItemRepository = FakeLotEquipmentItemRepository();
    teamMemberRepository = FakeLotTeamMemberRepository();
    lotVehicleRepository = FakeLotVehicleRepository();
    checklistItemRepository = FakeLotChecklistItemRepository();
    container = ProviderContainer(
      overrides: operationsProviderOverrides(
        equipmentItemRepository: equipmentItemRepository,
        teamMemberRepository: teamMemberRepository,
        lotVehicleRepository: lotVehicleRepository,
        checklistItemRepository: checklistItemRepository,
      ),
    );
  });

  tearDown(() => container.dispose());

  test('carrega equipamentos do lote', () async {
    equipmentItemRepository.insert(
      buildLotEquipmentItem(id: 'lei-1', lotId: 'lot-1'),
    );

    final items = await container.read(
      lotEquipmentItemsProvider('lot-1').future,
    );

    expect(items, hasLength(1));
    expect(items.first.equipmentName, 'Caixa de Som');
    expect(
      container.read(lotEquipmentItemsProvider('lot-9')),
      isA<AsyncValue>(),
    );
  });

  test('carrega equipe do lote', () async {
    teamMemberRepository.insert(
      buildLotTeamMember(id: 'ltm-1', lotId: 'lot-1'),
    );

    final items = await container.read(lotTeamMembersProvider('lot-1').future);

    expect(items, hasLength(1));
    expect(items.first.name, 'João Souza');
    expect(items.first.dailyRate, 45000);
  });

  test('carrega veículos do lote', () async {
    lotVehicleRepository.insert(buildLotVehicle(id: 'lv-1', lotId: 'lot-1'));

    final items = await container.read(lotVehiclesProvider('lot-1').future);

    expect(items, hasLength(1));
    expect(items.first.plate, 'ABC1D23');
  });

  test('carrega checklist do lote', () async {
    checklistItemRepository.insert(
      buildLotChecklistItem(id: 'lci-1', lotId: 'lot-1'),
    );

    final items = await container.read(
      lotChecklistItemsProvider('lot-1').future,
    );

    expect(items, hasLength(1));
    expect(items.first.title, 'Documentação do evento conferida');
  });

  test('lote sem filhos retorna lista vazia', () async {
    expect(
      (await container.read(lotEquipmentItemsProvider('lot-empty').future)),
      isEmpty,
    );
    expect(
      (await container.read(lotTeamMembersProvider('lot-empty').future)),
      isEmpty,
    );
    expect(
      (await container.read(lotVehiclesProvider('lot-empty').future)),
      isEmpty,
    );
    expect(
      (await container.read(lotChecklistItemsProvider('lot-empty').future)),
      isEmpty,
    );
  });
}
