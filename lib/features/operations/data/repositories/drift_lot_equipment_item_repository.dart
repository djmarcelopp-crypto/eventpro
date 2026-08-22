import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/operations/data/mappers/lot_equipment_item_mapper.dart';
import 'package:eventpro/features/operations/data/repositories/lot_equipment_item_repository.dart';
import 'package:eventpro/features/operations/models/lot_equipment_item.dart';

/// Drift-backed persistence for [LotEquipmentItem]. No business rules.
class DriftLotEquipmentItemRepository implements LotEquipmentItemRepository {
  DriftLotEquipmentItemRepository(this._database);

  final AppDatabase _database;

  @override
  Future<List<LotEquipmentItem>> listByLotId(String lotId) async {
    final rows = await _database.lotEquipmentItemsDao.getAllByLotId(lotId);
    return rows.map(LotEquipmentItemMapper.toDomain).toList(growable: false);
  }

  @override
  Future<LotEquipmentItem?> findById(String id) async {
    final row = await _database.lotEquipmentItemsDao.getById(id);
    if (row == null) {
      return null;
    }
    return LotEquipmentItemMapper.toDomain(row);
  }

  @override
  Future<void> insert(LotEquipmentItem item) async {
    await _database.lotEquipmentItemsDao.insertRow(
      LotEquipmentItemMapper.toInsertCompanion(item),
    );
  }

  @override
  Future<void> update(LotEquipmentItem item) async {
    final updated = await _database.lotEquipmentItemsDao.updateRow(
      LotEquipmentItemMapper.toUpdateCompanion(item),
    );
    if (!updated) {
      throw StateError('LotEquipmentItem not found for update: ${item.id}');
    }
  }

  @override
  Future<void> delete(String id) async {
    final deleted = await _database.lotEquipmentItemsDao.deleteById(id);
    if (!deleted) {
      throw StateError('LotEquipmentItem not found for delete: $id');
    }
  }
}
