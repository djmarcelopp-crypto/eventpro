import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/contract_clause_library_service.dart';
import 'contract_clause_library_repository_provider.dart';
import 'contracts_clock_provider.dart';

final contractClauseLibraryServiceProvider =
    Provider<ContractClauseLibraryService>((ref) {
      return ContractClauseLibraryService(
        repository: ref.watch(contractClauseLibraryRepositoryProvider),
        clock: ref.watch(contractsClockProvider),
      );
    });
