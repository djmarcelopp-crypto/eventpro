import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../quotes/models/quote.dart';
import '../../quotes/models/quote_status.dart';
import '../../quotes/providers/quote_repository_provider.dart';

/// Approved quotes eligible to originate an operational lot.
///
/// The final eligibility rule lives in the lot service (FASE 3C); this list
/// only surfaces the candidates for the NOVO LOTE OPERACIONAL flow.
final approvedQuotesProvider = FutureProvider<List<Quote>>((ref) async {
  final quotes = await ref.watch(quoteRepositoryProvider).listAll();
  return [
    for (final quote in quotes)
      if (quote.status == QuoteStatus.approved) quote,
  ];
});
