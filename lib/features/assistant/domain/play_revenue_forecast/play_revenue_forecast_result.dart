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
