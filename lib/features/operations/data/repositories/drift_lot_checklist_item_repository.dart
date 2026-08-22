import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/operations/data/mappers/lot_checklist_item_mapper.dart';
import 'package:eventpro/features/operations/data/repositories/lot_checklist_item_repository.dart';
import 'package:eventpro/features/operations/models/lot_checklist_item.dart';

/// Drift-backed persistence for [LotChecklistItem]. No business rules.
class DriftLotChecklistItemRepository implements LotChecklistItemRepository {
  DriftLotChecklistItemRepository(this._database);

  final AppDatabase _database;

  @override
  Future<List<LotChecklistItem>> listByLotId(String lotId) async {
    final rows = await _database.lotChecklistItemsDao.getAllByLotId(lotId);
    return rows.map(LotChecklistItemMapper.toDomain).toList(growable: false);
  }

  @override
  Future<LotChecklistItem?> findById(String id) async {
    final row = await _database.lotChecklistItemsDao.getById(id);
    if (row == null) {
      return null;
    }
    return LotChecklistItemMapper.toDomain(row);
  }

  @override
  Future<void> insert(LotChecklistItem item) async {
    await _database.lotChecklistItemsDao.insertRow(
      LotChecklistItemMapper.toInsertCompanion(item),
    );
  }

  @override
  Future<void> update(LotChecklistItem item) async {
    final updated = await _database.lotChecklistItemsDao.updateRow(
      LotChecklistItemMapper.toUpdateCompanion(item),
    );
    if (!updated) {
      throw StateError('LotChecklistItem not found for update: ${item.id}');
    }
  }

  @override
  Future<void> delete(String id) async {
    final deleted = await _database.lotChecklistItemsDao.deleteById(id);
    if (!deleted) {
      throw StateError('LotChecklistItem not found for delete: $id');
    }
  }
}
