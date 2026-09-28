part of '../app_database.dart';

@DriftAccessor(tables: [ContractEventSnapshots])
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
}
