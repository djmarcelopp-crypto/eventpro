/// FEATURE-019 — construction counters (no PII / entity IDs).
class PlayEvidenceLinkCoverageObservation {
  const PlayEvidenceLinkCoverageObservation({
    required this.linkCoverageBundlesBuilt,
    required this.toolReferencesSeen,
    required this.toolReferencesAccepted,
    required this.toolReferencesRejected,
    required this.duplicateLinksCollapsed,
    required this.exactEvidenceAssociations,
    required this.consultedSourceLinks,
    required this.linkCoverageEmpty,
    required this.linkCoverageFallbacks,
    this.durationMs,
  });

  final int linkCoverageBundlesBuilt;
  final int toolReferencesSeen;
  final int toolReferencesAccepted;
  final int toolReferencesRejected;
  final int duplicateLinksCollapsed;
  final int exactEvidenceAssociations;
  final int consultedSourceLinks;
  final int linkCoverageEmpty;
  final int linkCoverageFallbacks;
  final int? durationMs;

  Map<String, Object?> toDeterministicMap() => {
    'linkCoverageBundlesBuilt': linkCoverageBundlesBuilt,
    'toolReferencesSeen': toolReferencesSeen,
    'toolReferencesAccepted': toolReferencesAccepted,
    'toolReferencesRejected': toolReferencesRejected,
    'duplicateLinksCollapsed': duplicateLinksCollapsed,
    'exactEvidenceAssociations': exactEvidenceAssociations,
    'consultedSourceLinks': consultedSourceLinks,
    'linkCoverageEmpty': linkCoverageEmpty,
    'linkCoverageFallbacks': linkCoverageFallbacks,
    if (durationMs != null) 'durationMs': durationMs,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayEvidenceLinkCoverageObservation &&
          other.linkCoverageBundlesBuilt == linkCoverageBundlesBuilt &&
          other.toolReferencesSeen == toolReferencesSeen &&
          other.toolReferencesAccepted == toolReferencesAccepted &&
          other.toolReferencesRejected == toolReferencesRejected &&
          other.duplicateLinksCollapsed == duplicateLinksCollapsed &&
          other.exactEvidenceAssociations == exactEvidenceAssociations &&
          other.consultedSourceLinks == consultedSourceLinks &&
          other.linkCoverageEmpty == linkCoverageEmpty &&
          other.linkCoverageFallbacks == linkCoverageFallbacks &&
          other.durationMs == durationMs;

  @override
  int get hashCode => Object.hash(
    linkCoverageBundlesBuilt,
    toolReferencesSeen,
    toolReferencesAccepted,
    toolReferencesRejected,
    duplicateLinksCollapsed,
    exactEvidenceAssociations,
    consultedSourceLinks,
    linkCoverageEmpty,
    linkCoverageFallbacks,
    durationMs,
  );
}
