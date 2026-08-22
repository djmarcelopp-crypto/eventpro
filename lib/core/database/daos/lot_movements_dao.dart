part of '../app_database.dart';

@DriftAccessor(tables: [LotMovements])
class LotMovementsDao extends DatabaseAccessor<AppDatabase>
    with _$LotMovementsDaoMixin {
  LotMovementsDao(super.db);

  /// Movements for a lot ordered by [LotMovements.occurredAt] then creation.
  Future<List<LotMovementRow>> getAllByLotId(String lotId) {
    return (select(lotMovements)
          ..where((row) => row.lotId.equals(lotId))
          ..orderBy([
            (row) => OrderingTerm.asc(row.occurredAt),
            (row) => OrderingTerm.asc(row.createdAt),
          ]))
        .get();
  }

  Future<LotMovementRow?> getById(String id) {
    return (select(
      lotMovements,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
  }

  Future<void> insertRow(LotMovementsCompanion row) {
    return into(lotMovements).insert(row);
  }

  Future<bool> deleteById(String id) {
    return (delete(
      lotMovements,
    )..where((row) => row.id.equals(id))).go().then((rows) => rows > 0);
  }
}
