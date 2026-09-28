import 'package:drift/drift.dart';
import 'package:eventpro/core/database/app_database.dart';

/// Seeds the parent rows required by the lote operacional FK constraints.
/// Shared by repository tests of the operations feature.
Future<void> seedOperationalParents(AppDatabase database) async {
  await database
      .into(database.quotes)
      .insert(
        QuotesCompanion.insert(
          id: 'quote-1',
          number: 'ORC-2026-0001',
          status: 'approved',
          subtotalCents: 100_000,
          discountCents: 0,
          freightCents: 0,
          totalCents: 100_000,
          createdAt: 1_700_000_000_000,
          updatedAt: 1_700_000_000_000,
          approvedAt: const Value(1_700_000_000_000),
        ),
      );
  await database
      .into(database.quotes)
      .insert(
        QuotesCompanion.insert(
          id: 'quote-2',
          number: 'ORC-2026-0002',
          status: 'approved',
          subtotalCents: 50_000,
          discountCents: 0,
          freightCents: 0,
          totalCents: 50_000,
          createdAt: 1_700_000_000_000,
          updatedAt: 1_700_000_000_000,
          approvedAt: const Value(1_700_000_000_000),
        ),
      );
  await database
      .into(database.equipmentCategories)
      .insert(
        EquipmentCategoriesCompanion.insert(
          id: 'eq-cat-1',
          name: 'Som',
          active: true,
          createdAt: 1_700_000_000_000,
          updatedAt: 1_700_000_000_000,
        ),
      );
  await database
      .into(database.equipments)
      .insert(
        EquipmentsCompanion.insert(
          id: 'eq-1',
          name: 'Caixa de Som',
          description: 'JBL EON',
          categoryId: 'eq-cat-1',
          totalQuantity: 10,
          status: 'available',
          createdAt: 1_700_000_000_000,
          updatedAt: 1_700_000_000_000,
        ),
      );
  await database
      .into(database.equipments)
      .insert(
        EquipmentsCompanion.insert(
          id: 'eq-2',
          name: 'Mesa de Som',
          description: 'Yamaha',
          categoryId: 'eq-cat-1',
          totalQuantity: 4,
          status: 'available',
          createdAt: 1_700_000_000_000,
          updatedAt: 1_700_000_000_000,
        ),
      );
  await database
      .into(database.teamRoles)
      .insert(
        TeamRolesCompanion.insert(
          id: 'role-1',
          name: 'Técnico de Áudio',
          active: true,
          createdAt: 1_700_000_000_000,
          updatedAt: 1_700_000_000_000,
        ),
      );
  await database
      .into(database.teamRoles)
      .insert(
        TeamRolesCompanion.insert(
          id: 'role-2',
          name: 'Motorista',
          active: true,
          createdAt: 1_700_000_000_000,
          updatedAt: 1_700_000_000_000,
        ),
      );
  await database
      .into(database.teamMembers)
      .insert(
        TeamMembersCompanion.insert(
          id: 'member-1',
          name: 'João Souza',
          phone: '67999990000',
          roleId: 'role-1',
          dailyRate: 45_000,
          status: 'active',
          createdAt: 1_700_000_000_000,
          updatedAt: 1_700_000_000_000,
        ),
      );
  await database
      .into(database.teamMembers)
      .insert(
        TeamMembersCompanion.insert(
          id: 'member-2',
          name: 'Ana Lima',
          phone: '67999990001',
          roleId: 'role-2',
          dailyRate: 30_000,
          status: 'active',
          createdAt: 1_700_000_000_000,
          updatedAt: 1_700_000_000_000,
        ),
      );
  await database
      .into(database.vehicleTypes)
      .insert(
        VehicleTypesCompanion.insert(
          id: 'veh-type-1',
          name: 'Van',
          active: true,
          createdAt: 1_700_000_000_000,
          updatedAt: 1_700_000_000_000,
        ),
      );
  await database
      .into(database.vehicles)
      .insert(
        VehiclesCompanion.insert(
          id: 'veh-1',
          plate: 'ABC1D23',
          description: 'Van 12 lugares',
          vehicleTypeId: 'veh-type-1',
          payloadCapacityKg: 900.0,
          volumeCapacityM3: 4.0,
          status: 'available',
          createdAt: 1_700_000_000_000,
          updatedAt: 1_700_000_000_000,
        ),
      );
}

/// Inserts a minimal lot tied to `quote-1`. Returns its id.
Future<String> seedOperationalLot(
  AppDatabase database, {
  String id = 'lot-1',
  String number = 'LOT-2026-0001',
  String status = 'planned',
}) async {
  await database
      .into(database.operationalLots)
      .insert(
        OperationalLotsCompanion.insert(
          id: id,
          quoteId: 'quote-1',
          number: number,
          status: status,
          createdAt: 1_700_000_000_000,
          updatedAt: 1_700_000_000_000,
        ),
      );
  return id;
}
