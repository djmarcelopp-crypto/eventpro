import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/contract_recommended_clauses_resolver.dart';
import 'contract_clause_library_repository_provider.dart';
import 'contract_template_repository_provider.dart';

final contractRecommendedClausesResolverProvider =
    Provider<ContractRecommendedClausesResolver>((ref) {
      return ContractRecommendedClausesResolver(
        templateRepository: ref.watch(contractTemplateRepositoryProvider),
        libraryRepository: ref.watch(contractClauseLibraryRepositoryProvider),
      );
    });
