/// FEATURE-018 — construction metrics (no PII / raw text).
class PlayFollowUpContinuationObservation {
  const PlayFollowUpContinuationObservation({
    required this.followUpContinuitiesAttached,
    required this.followUpContinuityNoPending,
    required this.followUpContinuityStale,
    required this.followUpContinuityMismatched,
    required this.followUpContinuityFallbacks,
    this.durationMs = 0,
  });

  final int followUpContinuitiesAttached;
  final int followUpContinuityNoPending;
  final int followUpContinuityStale;
  final int followUpContinuityMismatched;
  final int followUpContinuityFallbacks;
  final int durationMs;

  Map<String, Object?> toDeterministicMap() => {
    'followUpContinuitiesAttached': followUpContinuitiesAttached,
    'followUpContinuityNoPending': followUpContinuityNoPending,
    'followUpContinuityStale': followUpContinuityStale,
    'followUpContinuityMismatched': followUpContinuityMismatched,
    'followUpContinuityFallbacks': followUpContinuityFallbacks,
    'durationMs': durationMs,
    'logsMessageContent': false,
  };
}
