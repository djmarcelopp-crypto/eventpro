import 'package:eventpro/core/database/database_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/contract_event_snapshot_repository.dart';
import '../data/repositories/drift_contract_event_snapshot_repository.dart';

final contractEventSnapshotRepositoryProvider =
    Provider<ContractEventSnapshotRepository>((ref) {
      return DriftContractEventSnapshotRepository(ref.watch(appDatabaseProvider));
    });
