/// FEATURE-015 — construction metrics (no message / claim content).
///
/// Presentation-only `sourceLinksResolved` lives outside this observation.
class PlayEvidenceExplorerObservation {
  const PlayEvidenceExplorerObservation({
    required this.evidenceBundlesBuilt,
    required this.evidenceGroupsBuilt,
    required this.evidenceItemsBuilt,
    required this.duplicateEvidenceCollapsed,
    required this.linkIntentsEmitted,
    required this.unavailableSources,
    required this.evidenceFallbacks,
    this.durationMs,
  });

  final int evidenceBundlesBuilt;
  final int evidenceGroupsBuilt;
  final int evidenceItemsBuilt;
  final int duplicateEvidenceCollapsed;
  final int linkIntentsEmitted;
  final int unavailableSources;
  final int evidenceFallbacks;
  final int? durationMs;

  Map<String, Object?> toDeterministicMap() => {
    'evidenceBundlesBuilt': evidenceBundlesBuilt,
    'evidenceGroupsBuilt': evidenceGroupsBuilt,
    'evidenceItemsBuilt': evidenceItemsBuilt,
    'duplicateEvidenceCollapsed': duplicateEvidenceCollapsed,
    'linkIntentsEmitted': linkIntentsEmitted,
    'unavailableSources': unavailableSources,
    'evidenceFallbacks': evidenceFallbacks,
    'durationMs': durationMs,
  };
}
