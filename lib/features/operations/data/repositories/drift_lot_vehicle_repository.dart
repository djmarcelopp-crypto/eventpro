import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/operations/data/mappers/lot_vehicle_mapper.dart';
import 'package:eventpro/features/operations/data/repositories/lot_vehicle_repository.dart';
import 'package:eventpro/features/operations/models/lot_vehicle.dart';

/// Drift-backed persistence for [LotVehicle]. No business rules.
class DriftLotVehicleRepository implements LotVehicleRepository {
  DriftLotVehicleRepository(this._database);

  final AppDatabase _database;

  @override
  Future<List<LotVehicle>> listByLotId(String lotId) async {
    final rows = await _database.lotVehiclesDao.getAllByLotId(lotId);
    return rows.map(LotVehicleMapper.toDomain).toList(growable: false);
  }

  @override
  Future<LotVehicle?> findById(String id) async {
    final row = await _database.lotVehiclesDao.getById(id);
    if (row == null) {
      return null;
    }
    return LotVehicleMapper.toDomain(row);
  }

  @override
  Future<void> insert(LotVehicle vehicle) async {
    await _database.lotVehiclesDao.insertRow(
      LotVehicleMapper.toInsertCompanion(vehicle),
    );
  }

  @override
  Future<void> update(LotVehicle vehicle) async {
    final updated = await _database.lotVehiclesDao.updateRow(
      LotVehicleMapper.toUpdateCompanion(vehicle),
    );
    if (!updated) {
      throw StateError('LotVehicle not found for update: ${vehicle.id}');
    }
  }

  @override
  Future<void> delete(String id) async {
    final deleted = await _database.lotVehiclesDao.deleteById(id);
    if (!deleted) {
      throw StateError('LotVehicle not found for delete: $id');
    }
  }
}
