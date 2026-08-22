import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/lot_team_member.dart';
import '../models/lot_vehicle.dart';
import 'lot_team_member_repository_provider.dart';
import 'lot_vehicle_repository_provider.dart';

/// Team lines of a lot, snapshot at creation time.
final lotTeamMembersProvider =
    FutureProvider.family<List<LotTeamMember>, String>((ref, lotId) {
      return ref.watch(lotTeamMemberRepositoryProvider).listByLotId(lotId);
    });

/// Vehicles linked to a lot.
final lotVehiclesProvider =
    FutureProvider.family<List<LotVehicle>, String>((ref, lotId) {
      return ref.watch(lotVehicleRepositoryProvider).listByLotId(lotId);
    });

