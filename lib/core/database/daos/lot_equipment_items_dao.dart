part of '../app_database.dart';

@DriftAccessor(tables: [LotEquipmentItems])
class LotEquipmentItemsDao extends DatabaseAccessor<AppDatabase>
    with _$LotEquipmentItemsDaoMixin {
  LotEquipmentItemsDao(super.db);

  Future<List<LotEquipmentItemRow>> getAllByLotId(String lotId) {
    return (select(lotEquipmentItems)
          ..where((row) => row.lotId.equals(lotId))
          ..orderBy([(row) => OrderingTerm.asc(row.createdAt)]))
        .get();
  }

  Future<LotEquipmentItemRow?> getById(String id) {
    return (select(
      lotEquipmentItems,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
  }

  Future<void> insertRow(LotEquipmentItemsCompanion row) {
    return into(lotEquipmentItems).insert(row);
  }

  Future<bool> updateRow(LotEquipmentItemsCompanion row) {
    return update(lotEquipmentItems).replace(row);
  }

  Future<bool> deleteById(String id) {
    return (delete(
      lotEquipmentItems,
    )..where((row) => row.id.equals(id))).go().then((rows) => rows > 0);
  }
}
