import 'package:eventpro/core/database/database_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/contract_clause_repository.dart';
import '../data/repositories/drift_contract_clause_repository.dart';

final contractClauseRepositoryProvider = Provider<ContractClauseRepository>(
  (ref) {
    return DriftContractClauseRepository(ref.watch(appDatabaseProvider));
  },
);
