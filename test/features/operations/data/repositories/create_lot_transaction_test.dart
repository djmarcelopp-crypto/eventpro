import 'dart:io';

import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/operations/data/repositories/drift_lot_checklist_item_repository.dart';
import 'package:eventpro/features/operations/data/repositories/drift_lot_equipment_item_repository.dart';
import 'package:eventpro/features/operations/data/repositories/drift_lot_team_member_repository.dart';
import 'package:eventpro/features/operations/data/repositories/drift_lot_vehicle_repository.dart';
import 'package:eventpro/features/operations/data/repositories/drift_operational_lot_repository.dart';
import 'package:eventpro/features/operations/models/lot_checklist_category.dart';
import 'package:eventpro/features/operations/models/lot_checklist_item.dart';
import 'package:eventpro/features/operations/models/lot_equipment_item.dart';
import 'package:eventpro/features/operations/models/lot_team_member.dart';
import 'package:eventpro/features/operations/models/lot_vehicle.dart';
import 'package:eventpro/features/operations/models/operational_lot.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../operations_database_helpers.dart';

void main() {
  group('OperationalLotRepository.createLot (transação real)', () {
    late Directory tempDir;
    late File dbFile;
    late AppDatabase database;
    late DriftOperationalLotRepository repository;

    final stamp = DateTime(2026, 7, 1, 9);

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'operational_lot_create_test_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
      database = AppDatabase.forTesting(dbFile);
      repository = DriftOperationalLotRepository(database);
      await seedOperationalParents(database);
    });

    tearDown(() async {
      await database.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    OperationalLot buildLot({String id = 'lot-graph'}) {
      return OperationalLot(
        id: id,
        quoteId: 'quote-1',
        number: 'LOT-2026-0000',
        status: OperationalLotStatus.planned,
        eventName: 'Casamento Ana & João',
        clientName: 'Ana Silva',
        eventDate: DateTime(2026, 3, 14),
        venueName: 'Espaço Villa',
        createdAt: stamp,
        updatedAt: stamp,
      );
    }

    LotEquipmentItem buildEquipmentItem({
      String id = 'leq-1',
      String lotId = 'lot-graph',
    }) {
      return LotEquipmentItem(
        id: id,
        lotId: lotId,
        equipmentId: 'eq-1',
        equipmentName: 'Caixa de Som',
        plannedQuantity: 4,
        createdAt: stamp,
        updatedAt: stamp,
      );
    }

    LotTeamMember buildTeamMember({String lotId = 'lot-graph'}) {
      return LotTeamMember(
        id: 'ltm-1',
        lotId: lotId,
        teamMemberId: 'member-1',
        roleId: 'role-1',
        name: 'João Souza',
        roleName: 'Técnico de Áudio',
        dailyRate: 40_000,
        professionalRating: 5,
        createdAt: stamp,
      );
    }

    LotVehicle buildVehicle({String lotId = 'lot-graph'}) {
      return LotVehicle(
        id: 'lveh-1',
        lotId: lotId,
        vehicleId: 'veh-1',
        plate: 'ABC1D23',
        driverTeamMemberId: 'member-1',
        createdAt: stamp,
        updatedAt: stamp,
      );
    }

    LotChecklistItem buildChecklistItem({String lotId = 'lot-graph'}) {
      return LotChecklistItem(
        id: 'lcl-1',
        lotId: lotId,
        title: 'Equipamentos separados e conferidos',
        category: LotChecklistCategory.equipment,
        sortOrder: 1,
        createdAt: stamp,
      );
    }

    test('persiste o grafo completo e retorna o número definitivo', () async {
      final persisted = await repository.createLot(
        year: 2026,
        lot: buildLot(),
        equipmentItems: [buildEquipmentItem()],
        teamMembers: [buildTeamMember()],
        vehicles: [buildVehicle()],
        checklistItems: [buildChecklistItem()],
      );

      expect(persisted.number, 'LOT-2026-0001');
      expect(persisted.id, 'lot-graph');

      final lot = await repository.findById('lot-graph');
      expect(lot, isNotNull);
      expect(lot!.number, 'LOT-2026-0001');

      final equipment = await DriftLotEquipmentItemRepository(
        database,
      ).listByLotId('lot-graph');
      expect(equipment, hasLength(1));
      expect(equipment.single.equipmentName, 'Caixa de Som');

      final team = await DriftLotTeamMemberRepository(
        database,
      ).listByLotId('lot-graph');
      expect(team, hasLength(1));
      expect(team.single.name, 'João Souza');
      expect(team.single.professionalRating, 5);

      final vehicles = await DriftLotVehicleRepository(
        database,
      ).listByLotId('lot-graph');
      expect(vehicles, hasLength(1));
      expect(vehicles.single.plate, 'ABC1D23');

      final checklist = await DriftLotChecklistItemRepository(
        database,
      ).listByLotId('lot-graph');
      expect(checklist, hasLength(1));
      expect(checklist.single.category, LotChecklistCategory.equipment);
    });

    test('falha em qualquer etapa faz rollback do grafo inteiro', () async {
      final duplicatedId = 'leq-dupe';

      await expectLater(
        repository.createLot(
          year: 2026,
          lot: buildLot(),
          equipmentItems: [
            buildEquipmentItem(id: duplicatedId),
            // Mesmo id de linha: o segundo insert viola a PK e aborta a
            // transação, forçando o rollback de lote + filhos.
            buildEquipmentItem(id: duplicatedId),
          ],
          teamMembers: [buildTeamMember()],
          vehicles: [buildVehicle()],
          checklistItems: [buildChecklistItem()],
        ),
        throwsA(isA<Exception>()),
      );

      expect(await repository.findById('lot-graph'), isNull);
      expect(
        await DriftLotEquipmentItemRepository(
          database,
        ).listByLotId('lot-graph'),
        isEmpty,
      );
      expect(
        await DriftLotTeamMemberRepository(database).listByLotId('lot-graph'),
        isEmpty,
      );
      expect(
        await DriftLotVehicleRepository(database).listByLotId('lot-graph'),
        isEmpty,
      );
      expect(
        await DriftLotChecklistItemRepository(
          database,
        ).listByLotId('lot-graph'),
        isEmpty,
      );
    });

    test('a sequência não avança quando a transação falha', () async {
      await expectLater(
        repository.createLot(
          year: 2026,
          lot: buildLot(id: 'lot-fail'),
          equipmentItems: [
            buildEquipmentItem(id: 'x', lotId: 'lot-fail'),
            buildEquipmentItem(id: 'x', lotId: 'lot-fail'),
          ],
          teamMembers: const [],
          vehicles: const [],
          checklistItems: const [],
        ),
        throwsA(isA<Exception>()),
      );

      final persisted = await repository.createLot(
        year: 2026,
        lot: buildLot(id: 'lot-ok'),
        equipmentItems: [buildEquipmentItem(lotId: 'lot-ok')],
        teamMembers: const [],
        vehicles: const [],
        checklistItems: const [],
      );

      expect(persisted.number, 'LOT-2026-0001');
    });
  });
}
