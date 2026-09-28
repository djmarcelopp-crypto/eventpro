import 'package:eventpro/features/equipment/providers/equipment_repository_provider.dart';
import 'package:eventpro/features/equipment/providers/quote_equipment_repository_provider.dart';
import 'package:eventpro/features/logistics/providers/quote_vehicle_repository_provider.dart';
import 'package:eventpro/features/logistics/providers/vehicle_repository_provider.dart';
import 'package:eventpro/features/operations/providers/lot_checklist_item_repository_provider.dart';
import 'package:eventpro/features/operations/providers/lot_checkpoint_repository_provider.dart';
import 'package:eventpro/features/operations/providers/lot_equipment_item_repository_provider.dart';
import 'package:eventpro/features/operations/providers/lot_movement_repository_provider.dart';
import 'package:eventpro/features/operations/providers/lot_status_history_repository_provider.dart';
import 'package:eventpro/features/operations/providers/lot_team_member_repository_provider.dart';
import 'package:eventpro/features/operations/providers/lot_vehicle_repository_provider.dart';
import 'package:eventpro/features/operations/providers/operational_lot_repository_provider.dart';
import 'package:eventpro/features/operations/providers/operations_clock_provider.dart';
import 'package:eventpro/features/quotes/providers/quote_repository_provider.dart';
import 'package:eventpro/features/team/providers/quote_team_repository_provider.dart';
import 'package:eventpro/features/team/providers/team_member_repository_provider.dart';
import 'package:eventpro/features/team/providers/team_role_repository_provider.dart';
import 'package:flutter_riverpod/misc.dart';

import '../../equipment/fakes/fake_equipment_repository.dart';
import '../../equipment/fakes/fake_quote_equipment_repository.dart';
import '../../logistics/fakes/fake_quote_vehicle_repository.dart';
import '../../logistics/fakes/fake_vehicle_repository.dart';
import '../../quotes/fakes/fake_quote_repository.dart';
import '../../team/fakes/fake_quote_team_repository.dart';
import '../../team/fakes/fake_team_member_repository.dart';
import '../../team/fakes/fake_team_role_repository.dart';
import '../fakes/fake_lot_checklist_item_repository.dart';
import '../fakes/fake_lot_checkpoint_repository.dart';
import '../fakes/fake_lot_equipment_item_repository.dart';
import '../fakes/fake_lot_movement_repository.dart';
import '../fakes/fake_lot_status_history_repository.dart';
import '../fakes/fake_lot_team_member_repository.dart';
import '../fakes/fake_lot_vehicle_repository.dart';
import '../fakes/fake_operational_lot_repository.dart';

/// Overrides for the LOTE OPERACIONAL provider layer. Services are composed
/// from the overridden repositories, so tests exercise the real wiring
/// (Service → Repository) with fakes at the storage boundary.
List<Override> operationsProviderOverrides({
  FakeOperationalLotRepository? lotRepository,
  FakeLotMovementRepository? movementRepository,
  FakeLotEquipmentItemRepository? equipmentItemRepository,
  FakeLotTeamMemberRepository? teamMemberRepository,
  FakeLotVehicleRepository? lotVehicleRepository,
  FakeLotChecklistItemRepository? checklistItemRepository,
  FakeLotCheckpointRepository? checkpointRepository,
  FakeLotStatusHistoryRepository? statusHistoryRepository,
  FakeQuoteRepository? quoteRepository,
  FakeQuoteEquipmentRepository? quoteEquipmentRepository,
  FakeEquipmentRepository? equipmentRepository,
  FakeQuoteTeamRepository? quoteTeamRepository,
  FakeTeamMemberRepository? memberRepository,
  FakeTeamRoleRepository? teamRoleRepository,
  FakeQuoteVehicleRepository? quoteVehicleRepository,
  FakeVehicleRepository? vehicleRepository,
  DateTime Function()? clock,
}) {
  return [
    operationalLotRepositoryProvider.overrideWithValue(
      lotRepository ?? FakeOperationalLotRepository(),
    ),
    lotMovementRepositoryProvider.overrideWithValue(
      movementRepository ?? FakeLotMovementRepository(),
    ),
    lotEquipmentItemRepositoryProvider.overrideWithValue(
      equipmentItemRepository ?? FakeLotEquipmentItemRepository(),
    ),
    lotTeamMemberRepositoryProvider.overrideWithValue(
      teamMemberRepository ?? FakeLotTeamMemberRepository(),
    ),
    lotVehicleRepositoryProvider.overrideWithValue(
      lotVehicleRepository ?? FakeLotVehicleRepository(),
    ),
    lotChecklistItemRepositoryProvider.overrideWithValue(
      checklistItemRepository ?? FakeLotChecklistItemRepository(),
    ),
    lotCheckpointRepositoryProvider.overrideWithValue(
      checkpointRepository ?? FakeLotCheckpointRepository(),
    ),
    lotStatusHistoryRepositoryProvider.overrideWithValue(
      statusHistoryRepository ?? FakeLotStatusHistoryRepository(),
    ),
    quoteRepositoryProvider.overrideWithValue(
      quoteRepository ?? FakeQuoteRepository(),
    ),
    quoteEquipmentRepositoryProvider.overrideWithValue(
      quoteEquipmentRepository ?? FakeQuoteEquipmentRepository(),
    ),
    equipmentRepositoryProvider.overrideWithValue(
      equipmentRepository ?? FakeEquipmentRepository(),
    ),
    quoteTeamRepositoryProvider.overrideWithValue(
      quoteTeamRepository ?? FakeQuoteTeamRepository(),
    ),
    teamMemberRepositoryProvider.overrideWithValue(
      memberRepository ?? FakeTeamMemberRepository(),
    ),
    teamRoleRepositoryProvider.overrideWithValue(
      teamRoleRepository ?? FakeTeamRoleRepository(),
    ),
    quoteVehicleRepositoryProvider.overrideWithValue(
      quoteVehicleRepository ?? FakeQuoteVehicleRepository(),
    ),
    vehicleRepositoryProvider.overrideWithValue(
      vehicleRepository ?? FakeVehicleRepository(),
    ),
    if (clock != null) operationsClockProvider.overrideWithValue(clock),
  ];
}
