part of '../app_database.dart';

@DriftAccessor(tables: [LotCheckpoints])
class LotCheckpointsDao extends DatabaseAccessor<AppDatabase>
    with _$LotCheckpointsDaoMixin {
  LotCheckpointsDao(super.db);

  /// Checkpoints for a lot ordered by [LotCheckpoints.occurredAt] then
  /// creation.
  Future<List<LotCheckpointRow>> getAllByLotId(String lotId) {
    return (select(lotCheckpoints)
          ..where((row) => row.lotId.equals(lotId))
          ..orderBy([
            (row) => OrderingTerm.asc(row.occurredAt),
            (row) => OrderingTerm.asc(row.createdAt),
          ]))
        .get();
  }

  Future<LotCheckpointRow?> getById(String id) {
    return (select(
      lotCheckpoints,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
  }

  Future<void> insertRow(LotCheckpointsCompanion row) {
    return into(lotCheckpoints).insert(row);
  }

  Future<bool> deleteById(String id) {
    return (delete(
      lotCheckpoints,
    )..where((row) => row.id.equals(id))).go().then((rows) => rows > 0);
  }
}
