import 'package:eventpro/features/equipment/models/equipment.dart';
import 'package:eventpro/features/equipment/models/equipment_status.dart';
import 'package:eventpro/features/equipment/models/quote_equipment.dart';
import 'package:eventpro/features/logistics/models/quote_vehicle.dart';
import 'package:eventpro/features/logistics/models/vehicle.dart';
import 'package:eventpro/features/logistics/models/vehicle_status.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/team/models/quote_team_member.dart';
import 'package:eventpro/features/team/models/team_member.dart';
import 'package:eventpro/features/team/models/team_member_status.dart';
import 'package:eventpro/features/team/models/team_role.dart';

import '../../equipment/fakes/fake_equipment_repository.dart';
import '../../equipment/fakes/fake_quote_equipment_repository.dart';
import '../../logistics/fakes/fake_quote_vehicle_repository.dart';
import '../../logistics/fakes/fake_vehicle_repository.dart';
import '../../team/fakes/fake_quote_team_repository.dart';
import '../../team/fakes/fake_team_member_repository.dart';
import '../../team/fakes/fake_team_role_repository.dart';

final _earlier = DateTime(2024, 1, 1);

Quote buildApprovedQuote({
  String id = 'quote-1',
  DateTime? eventDate,
}) {
  return Quote(
    id: id,
    number: 'ORC-2026-0001',
    status: QuoteStatus.approved,
    clientSnapshot: QuoteClientSnapshot(
      type: QuoteClientType.individual,
      displayName: 'Maria Silva',
    ),
    eventSnapshot: QuoteEventSnapshot(
      name: 'Casamento Ana & João',
      date: eventDate ?? DateTime(2026, 3, 14),
      venueName: 'Espaço Villa',
    ),
    items: const [],
    subtotalCents: 100_000,
    discountCents: 0,
    freightCents: 0,
    totalCents: 100_000,
    statusHistory: const [],
    createdAt: _earlier,
    updatedAt: _earlier,
  );
}

Quote buildDraftQuote({String id = 'quote-1'}) {
  return Quote(
    id: id,
    number: 'ORC-2026-0001',
    status: QuoteStatus.draft,
    clientSnapshot: QuoteClientSnapshot(
      type: QuoteClientType.individual,
      displayName: 'Maria Silva',
    ),
    eventSnapshot: QuoteEventSnapshot(
      name: 'Casamento Ana & João',
      date: DateTime(2026, 3, 14),
      venueName: 'Espaço Villa',
    ),
    items: const [],
    subtotalCents: 100_000,
    discountCents: 0,
    freightCents: 0,
    totalCents: 100_000,
    statusHistory: const [],
    createdAt: _earlier,
    updatedAt: _earlier,
  );
}

/// Seeds the quote + children repositories so `createFromQuote` finds every
/// referenced record (equipment, team, vehicles).
Future<void> seedFullQuoteRepositories({
  required FakeQuoteEquipmentRepository quoteEquipmentRepository,
  required FakeEquipmentRepository equipmentRepository,
  required FakeQuoteTeamRepository quoteTeamRepository,
  required FakeTeamMemberRepository teamMemberRepository,
  required FakeTeamRoleRepository teamRoleRepository,
  required FakeQuoteVehicleRepository quoteVehicleRepository,
  required FakeVehicleRepository vehicleRepository,
  String quoteId = 'quote-1',
  bool withEquipment = true,
  bool withTeam = true,
  bool withVehicles = true,
}) async {
  if (withEquipment) {
    await equipmentRepository.insert(
      Equipment(
        id: 'eq-1',
        name: 'Caixa de Som',
        categoryId: 'cat-1',
        totalQuantity: 10,
        status: EquipmentStatus.available,
        createdAt: _earlier,
        updatedAt: _earlier,
      ),
    );
    await quoteEquipmentRepository.insert(
      QuoteEquipment(
        id: 'qe-1',
        quoteId: quoteId,
        equipmentId: 'eq-1',
        quantity: 4,
        createdAt: _earlier,
        updatedAt: _earlier,
      ),
    );
  }
  if (withTeam) {
    await teamRoleRepository.insert(
      TeamRole(
        id: 'role-1',
        name: 'Técnico de Áudio',
        createdAt: _earlier,
        updatedAt: _earlier,
      ),
    );
    await teamMemberRepository.insert(
      TeamMember(
        id: 'member-1',
        name: 'João Souza',
        phone: '67999990000',
        roleId: 'role-1',
        dailyRate: 45_000,
        status: TeamMemberStatus.active,
        professionalRating: 5,
        createdAt: _earlier,
        updatedAt: _earlier,
      ),
    );
    await quoteTeamRepository.insert(
      QuoteTeamMember(
        id: 'qt-1',
        quoteId: quoteId,
        teamMemberId: 'member-1',
        roleId: 'role-1',
        dailyRate: 40_000,
        createdAt: _earlier,
        updatedAt: _earlier,
      ),
    );
  }
  if (withVehicles) {
    await vehicleRepository.insert(
      Vehicle(
        id: 'veh-1',
        plate: 'ABC1D23',
        vehicleTypeId: 'vt-1',
        payloadCapacityKg: 900,
        volumeCapacityM3: 4,
        status: VehicleStatus.available,
        createdAt: _earlier,
        updatedAt: _earlier,
      ),
    );
    await quoteVehicleRepository.insert(
      QuoteVehicle(
        id: 'qv-1',
        quoteId: quoteId,
        vehicleId: 'veh-1',
        freightCostCents: 50_000,
        driverTeamMemberId: 'member-1',
        plannedDepartureAt: DateTime(2026, 3, 14, 8),
        plannedReturnAt: DateTime(2026, 3, 14, 23),
        createdAt: _earlier,
        updatedAt: _earlier,
      ),
    );
  }
}
