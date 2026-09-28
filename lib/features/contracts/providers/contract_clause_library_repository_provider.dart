import 'package:eventpro/core/database/database_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/contract_clause_library_repository.dart';
import '../data/repositories/drift_contract_clause_library_repository.dart';

final contractClauseLibraryRepositoryProvider =
    Provider<ContractClauseLibraryRepository>((ref) {
      return DriftContractClauseLibraryRepository(
        ref.watch(appDatabaseProvider),
      );
    });
