import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/operations/data/mappers/lot_status_history_mapper.dart';
import 'package:eventpro/features/operations/data/repositories/lot_status_history_repository.dart';
import 'package:eventpro/features/operations/models/lot_status_history_entry.dart';

/// Drift-backed persistence for [LotStatusHistoryEntry]. No business rules.
class DriftLotStatusHistoryRepository implements LotStatusHistoryRepository {
  DriftLotStatusHistoryRepository(this._database);

  final AppDatabase _database;

  @override
  Future<List<LotStatusHistoryEntry>> listByLotId(String lotId) async {
    final rows = await _database.lotStatusHistoryDao.getAllByLotId(lotId);
    return rows.map(LotStatusHistoryMapper.toDomain).toList(growable: false);
  }

  @override
  Future<LotStatusHistoryEntry?> findById(String id) async {
    final row = await _database.lotStatusHistoryDao.getById(id);
    if (row == null) {
      return null;
    }
    return LotStatusHistoryMapper.toDomain(row);
  }

  @override
  Future<void> insert(LotStatusHistoryEntry entry) async {
    await _database.lotStatusHistoryDao.insertRow(
      LotStatusHistoryMapper.toInsertCompanion(entry),
    );
  }
}
