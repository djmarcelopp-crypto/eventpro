import 'package:eventpro/core/database/database_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/drift_lot_vehicle_repository.dart';
import '../data/repositories/lot_vehicle_repository.dart';

final lotVehicleRepositoryProvider = Provider<LotVehicleRepository>((ref) {
  return DriftLotVehicleRepository(ref.watch(appDatabaseProvider));
});
