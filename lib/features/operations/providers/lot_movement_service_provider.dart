import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/lot_movement_service.dart';
import 'lot_movement_repository_provider.dart';
import 'lot_vehicle_repository_provider.dart';
import 'operational_lot_repository_provider.dart';
import 'operations_clock_provider.dart';

/// Composes [LotMovementService] with its repository contracts.
final lotMovementServiceProvider = Provider<LotMovementService>((ref) {
  return LotMovementService(
    movementRepository: ref.watch(lotMovementRepositoryProvider),
    lotRepository: ref.watch(operationalLotRepositoryProvider),
    vehicleRepository: ref.watch(lotVehicleRepositoryProvider),
    clock: ref.watch(operationsClockProvider),
  );
});
