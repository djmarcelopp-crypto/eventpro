import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/operations/data/mappers/lot_movement_mapper.dart';
import 'package:eventpro/features/operations/data/repositories/lot_movement_repository.dart';
import 'package:eventpro/features/operations/models/lot_movement.dart';

/// Drift-backed persistence for [LotMovement]. No business rules.
class DriftLotMovementRepository implements LotMovementRepository {
  DriftLotMovementRepository(this._database);

  final AppDatabase _database;

  @override
  Future<List<LotMovement>> listByLotId(String lotId) async {
    final rows = await _database.lotMovementsDao.getAllByLotId(lotId);
    return rows.map(LotMovementMapper.toDomain).toList(growable: false);
  }

  @override
  Future<LotMovement?> findById(String id) async {
    final row = await _database.lotMovementsDao.getById(id);
    if (row == null) {
      return null;
    }
    return LotMovementMapper.toDomain(row);
  }

  @override
  Future<void> insert(LotMovement movement) async {
    await _database.lotMovementsDao.insertRow(
      LotMovementMapper.toInsertCompanion(movement),
    );
  }

  @override
  Future<void> delete(String id) async {
    final deleted = await _database.lotMovementsDao.deleteById(id);
    if (!deleted) {
      throw StateError('LotMovement not found for delete: $id');
    }
  }
}
