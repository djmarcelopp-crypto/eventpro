import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:eventpro/features/assistant/domain/play_contract_summary/play_contract_summary.dart';
import 'package:eventpro/features/contracts/assistant/contracts_play_contract_summary_adapter.dart';
import 'package:eventpro/features/contracts/providers/contract_repository_provider.dart';
import 'package:eventpro/features/quotes/providers/quote_repository_provider.dart';

/// App composition root for PLAY contract-summary reads.
///
/// Knows assistant contracts, the contracts adapter, [contractRepositoryProvider]
/// and the quote repository used only to resolve a contract's originating quote
/// to its **public** number.
///
/// READ-ONLY: the port exposes lookup by public number and nothing else. No
/// contract write port is provided anywhere, so no PLAY surface can create,
/// edit, approve, cancel or alter a contract — and `ContractEventSnapshot`,
/// `QuoteEventSnapshot` and post-creation snapshot immutability are never in
/// this path.
final playContractSummaryPortProvider = Provider<PlayContractSummaryPort>((ref) {
  final contracts = ref.watch(contractRepositoryProvider);
  final quotes = ref.watch(quoteRepositoryProvider);
  return ContractsPlayContractSummaryAdapter(
    repository: contracts,
    quoteNumberResolver: (quoteId) async =>
        (await quotes.findById(quoteId))?.number,
  );
});
