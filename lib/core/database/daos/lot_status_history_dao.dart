part of '../app_database.dart';

@DriftAccessor(tables: [LotStatusHistory])
class LotStatusHistoryDao extends DatabaseAccessor<AppDatabase>
    with _$LotStatusHistoryDaoMixin {
  LotStatusHistoryDao(super.db);

  /// Status changes for a lot ordered by [LotStatusHistory.changedAt] then
  /// creation.
  Future<List<LotStatusHistoryRow>> getAllByLotId(String lotId) {
    return (select(lotStatusHistory)
          ..where((row) => row.lotId.equals(lotId))
          ..orderBy([
            (row) => OrderingTerm.asc(row.changedAt),
            (row) => OrderingTerm.asc(row.createdAt),
          ]))
        .get();
  }

  Future<LotStatusHistoryRow?> getById(String id) {
    return (select(
      lotStatusHistory,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
  }

  Future<void> insertRow(LotStatusHistoryCompanion row) {
    return into(lotStatusHistory).insert(row);
  }
}
