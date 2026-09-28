import 'package:eventpro/features/contracts/data/repositories/contract_event_snapshot_repository.dart';
import 'package:eventpro/features/contracts/models/contract_event_snapshot.dart';

class FakeContractEventSnapshotRepository
    implements ContractEventSnapshotRepository {
  FakeContractEventSnapshotRepository({
    List<ContractEventSnapshot>? initialSnapshots,
  }) : _snapshots = List<ContractEventSnapshot>.from(
         initialSnapshots ?? const [],
       );

  final List<ContractEventSnapshot> _snapshots;
  var shouldFailOnNextOperation = false;

  @override
  Future<ContractEventSnapshot?> findByContractId(String contractId) async {
    _failIfRequested();
    for (final snapshot in _snapshots) {
      if (snapshot.contractId == contractId) return snapshot;
    }
    return null;
  }

  @override
  Future<void> insert(ContractEventSnapshot snapshot) async {
    _failIfRequested();
    _snapshots.add(snapshot);
  }

  void _failIfRequested() {
    if (!shouldFailOnNextOperation) return;
    shouldFailOnNextOperation = false;
    throw StateError('Simulated repository failure');
  }
}
