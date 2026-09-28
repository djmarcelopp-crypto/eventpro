/// C4 — internal observation of a synthesis turn (diagnostics only, never
/// rendered to the user).
class PlaySynthesisObservation {
  const PlaySynthesisObservation({
    required this.timestamp,
    required this.durationMs,
    required this.statusLabel,
    required this.responsesSynthesized,
    required this.sectionsSynthesized,
    required this.itemsSynthesized,
    required this.alertsRaised,
    required this.recommendationsRaised,
    required this.synthesisFallbacks,
  });

  final DateTime timestamp;
  final int durationMs;
  final String statusLabel;
  final int responsesSynthesized;
  final int sectionsSynthesized;
  final int itemsSynthesized;
  final int alertsRaised;
  final int recommendationsRaised;
  final int synthesisFallbacks;

  Map<String, Object?> toDeterministicMap() => {
    'durationMs': durationMs,
    'statusLabel': statusLabel,
    'responsesSynthesized': responsesSynthesized,
    'sectionsSynthesized': sectionsSynthesized,
    'itemsSynthesized': itemsSynthesized,
    'alertsRaised': alertsRaised,
    'recommendationsRaised': recommendationsRaised,
    'synthesisFallbacks': synthesisFallbacks,
    'createsFact': false,
    'createsAction': false,
    'altersErp': false,
  };
}

/// C4 — records synthesis observations (defaults to no-op).
abstract class PlaySynthesisObserver {
  void record(PlaySynthesisObservation observation);
}

/// C4 — no-op observer.
class NoopPlaySynthesisObserver implements PlaySynthesisObserver {
  const NoopPlaySynthesisObserver();

  @override
  void record(PlaySynthesisObservation observation) {}
}
