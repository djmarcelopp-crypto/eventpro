import 'play_revenue_forecast_projection.dart';

/// Typed outcomes of a PLAY revenue-forecast lookup.
///
/// Mirrors `play_contract_summary_lookup_result.dart`. There is intentionally
/// no "written"/"updated" variant — CP-6 is read-only, exactly like CP-4.
sealed class PlayRevenueForecastResult {
  const PlayRevenueForecastResult();
}

/// At least one signed contract has an event inside the period.
final class PlayRevenueForecastFound extends PlayRevenueForecastResult {
  const PlayRevenueForecastFound(this.projection);

  final PlayRevenueForecastProjection projection;
}

/// The period is valid but no signed contract has an event inside it. This is a
/// real answer (zero), not a failure.
final class PlayRevenueForecastEmpty extends PlayRevenueForecastResult {
  const PlayRevenueForecastEmpty({
    required this.periodFrom,
    required this.periodTo,
  });

  final DateTime periodFrom;
  final DateTime periodTo;
}

/// No period could be pinned to the question ("quanto vou faturar?" without a
/// date). The assistant asks for it instead of summing an invented window.
final class PlayRevenueForecastMissingPeriod extends PlayRevenueForecastResult {
  const PlayRevenueForecastMissingPeriod();
}

/// The read **worked**, but the data does not close a total: a signed contract
/// inside the period has no resolvable value, or a signed contract has no event
/// date to be placed in time.
///
/// Deliberately distinct from [PlayRevenueForecastInternalFallback]: there the
/// read failed and retrying may help; here retrying changes nothing, and the
/// honest answer is to say which contracts blocked the total — never "R$ 0,00",
/// which would be an invented reassurance.
final class PlayRevenueForecastIncomplete extends PlayRevenueForecastResult {
  const PlayRevenueForecastIncomplete({
    required this.periodFrom,
    required this.periodTo,
    this.unpricedInPeriodCount = 0,
    this.undatedContractCount = 0,
  });

  final DateTime periodFrom;
  final DateTime periodTo;

  /// Signed contracts inside the period whose value could not be resolved.
  final int unpricedInPeriodCount;

  /// Signed contracts without an event date, which cannot be placed in time.
  final int undatedContractCount;
}

/// The period itself is invalid (end before start).
final class PlayRevenueForecastInvalidPeriod extends PlayRevenueForecastResult {
  const PlayRevenueForecastInvalidPeriod();
}

/// The structured contract read capability is not enabled.
final class PlayRevenueForecastCapabilityDisabled
    extends PlayRevenueForecastResult {
  const PlayRevenueForecastCapabilityDisabled();
}

/// The ERP could not be read. Never becomes a reassuring "zero".
final class PlayRevenueForecastInternalFallback extends PlayRevenueForecastResult {
  const PlayRevenueForecastInternalFallback();
}
