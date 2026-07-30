import 'play_quote_summary_projection.dart';

/// Typed outcomes of a PLAY quote-summary lookup.
sealed class PlayQuoteSummaryLookupResult {
  const PlayQuoteSummaryLookupResult();
}

final class PlayQuoteSummaryCapabilityDisabled
    extends PlayQuoteSummaryLookupResult {
  const PlayQuoteSummaryCapabilityDisabled();
}

final class PlayQuoteSummaryInvalidNumber extends PlayQuoteSummaryLookupResult {
  const PlayQuoteSummaryInvalidNumber();
}

final class PlayQuoteSummaryNotFound extends PlayQuoteSummaryLookupResult {
  const PlayQuoteSummaryNotFound(this.publicNumber);

  final String publicNumber;
}

final class PlayQuoteSummaryFound extends PlayQuoteSummaryLookupResult {
  const PlayQuoteSummaryFound(this.projection);

  final PlayQuoteSummaryProjection projection;
}

final class PlayQuoteSummaryDataIntegrityConflict
    extends PlayQuoteSummaryLookupResult {
  const PlayQuoteSummaryDataIntegrityConflict(this.publicNumber);

  final String publicNumber;
}

final class PlayQuoteSummaryInternalFallback
    extends PlayQuoteSummaryLookupResult {
  const PlayQuoteSummaryInternalFallback();
}
