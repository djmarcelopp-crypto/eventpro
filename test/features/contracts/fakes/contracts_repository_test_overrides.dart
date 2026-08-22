import 'package:eventpro/features/contracts/providers/contract_clause_library_repository_provider.dart';
import 'package:eventpro/features/contracts/providers/contract_clause_repository_provider.dart';
import 'package:eventpro/features/contracts/providers/contract_repository_provider.dart';
import 'package:eventpro/features/contracts/providers/contract_template_repository_provider.dart';
import 'package:eventpro/features/contracts/providers/contracts_clock_provider.dart';
import 'package:eventpro/features/quotes/providers/quote_repository_provider.dart';
import 'package:flutter_riverpod/misc.dart';

import '../../quotes/fakes/fake_quote_repository.dart';
import 'fake_contract_clause_library_repository.dart';
import 'fake_contract_clause_repository.dart';
import 'fake_contract_repository.dart';
import 'fake_contract_template_repository.dart';

/// Overrides mínimos para o bootstrap da aplicação: o `AppBootstrapNotifier`
/// executa o seed da biblioteca de cláusulas e o seed dos 6 MODELOS DE
/// CONTRATO PREMIUM no startup. Testes de outros módulos que montam
/// `EventProApp` sem abrir o banco Drift real precisam sobrescrever os
/// repositórios de contratos e da biblioteca usados pelos seeds.
///
/// Diferente de [contractsRepositoryOverrides], este helper NÃO sobrescreve
/// `quoteRepositoryProvider` — evita conflito com os overrides de Orçamentos
/// já presentes nesses testes (Riverpod não permite sobrescrever o mesmo
/// provider duas vezes).
List<Override> contractBootstrapOverrides({
  FakeContractClauseLibraryRepository? clauseLibraryRepository,
  FakeContractTemplateRepository? templateRepository,
  FakeContractRepository? contractRepository,
}) {
  return [
    contractClauseLibraryRepositoryProvider.overrideWithValue(
      clauseLibraryRepository ?? FakeContractClauseLibraryRepository(),
    ),
    contractTemplateRepositoryProvider.overrideWithValue(
      templateRepository ?? FakeContractTemplateRepository(),
    ),
    contractRepositoryProvider.overrideWithValue(
      contractRepository ?? FakeContractRepository(),
    ),
  ];
}

List<Override> contractsRepositoryOverrides({
  FakeContractRepository? contractRepository,
  FakeContractTemplateRepository? templateRepository,
  FakeQuoteRepository? quoteRepository,
  FakeContractClauseRepository? clauseRepository,
  FakeContractClauseLibraryRepository? clauseLibraryRepository,
  DateTime Function()? clock,
}) {
  return [
    contractRepositoryProvider.overrideWithValue(
      contractRepository ?? FakeContractRepository(),
    ),
    contractTemplateRepositoryProvider.overrideWithValue(
      templateRepository ?? FakeContractTemplateRepository(),
    ),
    contractClauseRepositoryProvider.overrideWithValue(
      clauseRepository ?? FakeContractClauseRepository(),
    ),
    contractClauseLibraryRepositoryProvider.overrideWithValue(
      clauseLibraryRepository ?? FakeContractClauseLibraryRepository(),
    ),
    quoteRepositoryProvider.overrideWithValue(
      quoteRepository ?? FakeQuoteRepository(),
    ),
    if (clock != null) contractsClockProvider.overrideWithValue(clock),
  ];
}
