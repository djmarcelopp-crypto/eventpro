import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/contracts/data/mappers/contract_event_snapshot_mapper.dart';
import 'package:eventpro/features/contracts/data/repositories/contract_event_snapshot_repository.dart';
import 'package:eventpro/features/contracts/models/contract_event_snapshot.dart';

/// Drift-backed persistence for [ContractEventSnapshot]. Insert/read only —
/// the snapshot is frozen at contract creation and never updated.
class DriftContractEventSnapshotRepository
    implements ContractEventSnapshotRepository {
  DriftContractEventSnapshotRepository(this._database);

  final AppDatabase _database;

  @override
  Future<ContractEventSnapshot?> findByContractId(String contractId) async {
    final row = await _database.contractEventSnapshotsDao.getByContractId(
      contractId,
    );
    if (row == null) return null;
    final dayTimes = await _database.contractEventSnapshotsDao
        .getDayTimesByContractId(contractId);
    return ContractEventSnapshotMapper.toDomain(row, dayTimeRows: dayTimes);
  }

  @override
  Future<void> insert(ContractEventSnapshot snapshot) async {
    await _database.contractEventSnapshotsDao.insertRow(
      ContractEventSnapshotMapper.toInsertCompanion(snapshot),
    );
    await _database.contractEventSnapshotsDao.insertDayTimeRows(
      ContractEventSnapshotMapper.toDayTimeCompanions(snapshot),
    );
  }
}
