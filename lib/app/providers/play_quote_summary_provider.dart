import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:eventpro/features/assistant/domain/play_quote_summary/play_quote_summary.dart';
import 'package:eventpro/features/quotes/assistant/quotes_play_quote_summary_adapter.dart';
import 'package:eventpro/features/quotes/providers/quote_repository_provider.dart';

/// App composition root for PLAY quote-summary reads.
///
/// Knows assistant contracts, quotes adapter and [quoteRepositoryProvider].
/// PLAY widgets receive only [PlayQuoteSummaryPort] via constructor injection.
final playQuoteSummaryPortProvider = Provider<PlayQuoteSummaryPort>((ref) {
  final repository = ref.watch(quoteRepositoryProvider);
  return QuotesPlayQuoteSummaryAdapter(repository: repository);
});
