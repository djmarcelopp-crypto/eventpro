part of '../app_database.dart';

@DriftAccessor(tables: [ContractEventSnapshots, ContractEventDayTimes])
class ContractEventSnapshotsDao extends DatabaseAccessor<AppDatabase>
    with _$ContractEventSnapshotsDaoMixin {
  ContractEventSnapshotsDao(super.db);

  /// The frozen event snapshot of [contractId], or `null` when the contract has
  /// none (e.g. a contract created before the v33 migration whose quote had no
  /// event snapshot).
  Future<ContractEventSnapshotRow?> getByContractId(String contractId) {
    return (select(contractEventSnapshots)
          ..where((row) => row.contractId.equals(contractId)))
        .getSingleOrNull();
  }

  Future<void> insertRow(ContractEventSnapshotsCompanion row) {
    return into(contractEventSnapshots).insert(row);
  }

  /// Frozen per-day times of [contractId], in `day_date` order (ISO sorts
  /// chronologically). Empty for every snapshot taken before the v36 migration
  /// — which reads exactly as "each day inherits the frozen global times".
  Future<List<ContractEventDayTimeRow>> getDayTimesByContractId(
    String contractId,
  ) {
    return (select(contractEventDayTimes)
          ..where((row) => row.contractId.equals(contractId))
          ..orderBy([(row) => OrderingTerm.asc(row.dayDate)]))
        .get();
  }

  /// Inserts the frozen per-day times of a contract in a single batch. The
  /// snapshot is written once and never updated, so there is no replace path.
  Future<void> insertDayTimeRows(
    List<ContractEventDayTimesCompanion> rows,
  ) async {
    if (rows.isEmpty) {
      return;
    }
    await batch((batch) => batch.insertAll(contractEventDayTimes, rows));
  }
}
