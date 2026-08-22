part of '../app_database.dart';

@DriftAccessor(tables: [LotChecklistItems])
class LotChecklistItemsDao extends DatabaseAccessor<AppDatabase>
    with _$LotChecklistItemsDaoMixin {
  LotChecklistItemsDao(super.db);

  /// Items for a lot ordered by [LotChecklistItems.sortOrder] then creation.
  Future<List<LotChecklistItemRow>> getAllByLotId(String lotId) {
    return (select(lotChecklistItems)
          ..where((row) => row.lotId.equals(lotId))
          ..orderBy([
            (row) => OrderingTerm.asc(row.sortOrder),
            (row) => OrderingTerm.asc(row.createdAt),
          ]))
        .get();
  }

  Future<LotChecklistItemRow?> getById(String id) {
    return (select(
      lotChecklistItems,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
  }

  Future<void> insertRow(LotChecklistItemsCompanion row) {
    return into(lotChecklistItems).insert(row);
  }

  Future<bool> updateRow(LotChecklistItemsCompanion row) {
    return update(lotChecklistItems).replace(row);
  }

  Future<bool> deleteById(String id) {
    return (delete(
      lotChecklistItems,
    )..where((row) => row.id.equals(id))).go().then((rows) => rows > 0);
  }
}
