import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/contract_clause_service.dart';
import 'contract_clause_repository_provider.dart';
import 'contract_repository_provider.dart';
import 'contracts_clock_provider.dart';

final contractClauseServiceProvider = Provider<ContractClauseService>((ref) {
  return ContractClauseService(
    contractRepository: ref.watch(contractRepositoryProvider),
    clauseRepository: ref.watch(contractClauseRepositoryProvider),
    clock: ref.watch(contractsClockProvider),
  );
});
