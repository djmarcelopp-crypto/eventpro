import 'package:eventpro/features/equipment/providers/equipment_repository_provider.dart';
import 'package:eventpro/features/equipment/providers/quote_equipment_repository_provider.dart';
import 'package:eventpro/features/logistics/providers/quote_vehicle_repository_provider.dart';
import 'package:eventpro/features/logistics/providers/vehicle_repository_provider.dart';
import 'package:eventpro/features/quotes/providers/quote_repository_provider.dart';
import 'package:eventpro/features/team/providers/quote_team_repository_provider.dart';
import 'package:eventpro/features/team/providers/team_member_repository_provider.dart';
import 'package:eventpro/features/team/providers/team_role_repository_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/operational_lot_service.dart';
import 'lot_status_history_repository_provider.dart';
import 'operational_lot_repository_provider.dart';
import 'operations_clock_provider.dart';

/// Composes [OperationalLotService] with the repository contracts it needs.
/// Follows the `*ServiceProvider` composition pattern of the project
/// (Service → Repository → DAO → Drift; no direct DB access here).
final operationalLotServiceProvider = Provider<OperationalLotService>((ref) {
  return OperationalLotService(
    lotRepository: ref.watch(operationalLotRepositoryProvider),
    quoteRepository: ref.watch(quoteRepositoryProvider),
    quoteEquipmentRepository: ref.watch(quoteEquipmentRepositoryProvider),
    equipmentRepository: ref.watch(equipmentRepositoryProvider),
    quoteTeamRepository: ref.watch(quoteTeamRepositoryProvider),
    teamMemberRepository: ref.watch(teamMemberRepositoryProvider),
    teamRoleRepository: ref.watch(teamRoleRepositoryProvider),
    quoteVehicleRepository: ref.watch(quoteVehicleRepositoryProvider),
    vehicleRepository: ref.watch(vehicleRepositoryProvider),
    clock: ref.watch(operationsClockProvider),
    historyRepository: ref.watch(lotStatusHistoryRepositoryProvider),
  );
});
