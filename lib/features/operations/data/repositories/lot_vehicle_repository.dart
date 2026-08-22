import 'package:eventpro/features/operations/models/lot_vehicle.dart';

/// Domain contract for persisting [LotVehicle] link rows.
abstract class LotVehicleRepository {
  /// Vehicles for a given lot, ordered by [LotVehicle.createdAt].
  Future<List<LotVehicle>> listByLotId(String lotId);

  Future<LotVehicle?> findById(String id);

  Future<void> insert(LotVehicle vehicle);

  Future<void> update(LotVehicle vehicle);

  Future<void> delete(String id);
}
