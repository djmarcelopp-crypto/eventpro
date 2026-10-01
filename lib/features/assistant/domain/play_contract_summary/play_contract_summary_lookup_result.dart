import 'play_contract_summary_projection.dart';

/// Typed outcomes of a PLAY contract-summary lookup.
///
/// Mirrors `play_quote_summary_lookup_result.dart`. There is intentionally no
/// "written"/"updated" variant — CP-4 is read-only.
sealed class PlayContractSummaryLookupResult {
  const PlayContractSummaryLookupResult();
}

final class PlayContractSummaryCapabilityDisabled
    extends PlayContractSummaryLookupResult {
  const PlayContractSummaryCapabilityDisabled();
}

final class PlayContractSummaryInvalidNumber
    extends PlayContractSummaryLookupResult {
  const PlayContractSummaryInvalidNumber();
}

final class PlayContractSummaryNotFound extends PlayContractSummaryLookupResult {
  const PlayContractSummaryNotFound(this.publicNumber);

  final String publicNumber;
}

final class PlayContractSummaryFound extends PlayContractSummaryLookupResult {
  const PlayContractSummaryFound(this.projection);

  final PlayContractSummaryProjection projection;
}

final class PlayContractSummaryDataIntegrityConflict
    extends PlayContractSummaryLookupResult {
  const PlayContractSummaryDataIntegrityConflict(this.publicNumber);

  final String publicNumber;
}

final class PlayContractSummaryInternalFallback
    extends PlayContractSummaryLookupResult {
  const PlayContractSummaryInternalFallback();
}
