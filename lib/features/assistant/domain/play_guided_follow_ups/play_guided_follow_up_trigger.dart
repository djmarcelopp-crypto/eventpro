import '../play_decision_brief/play_decision_brief_coverage.dart';
import '../play_evidence_explorer/play_evidence_availability.dart';
import '../play_evidence_explorer/play_evidence_classification.dart';

/// FEATURE-017 — canonical structured trigger (no free text).
enum PlayGuidedFollowUpTriggerSource {
  limitation,
  evidence,
  coverage,
  noEvidence,
}

class PlayGuidedFollowUpTrigger {
  const PlayGuidedFollowUpTrigger({
    required this.source,
    this.code,
    this.classification,
    this.coverage,
    this.availability,
    this.priorityRank = 99,
  });

  final PlayGuidedFollowUpTriggerSource source;
  final String? code;
  final PlayEvidenceClassification? classification;
  final PlayDecisionBriefCoverage? coverage;
  final PlayEvidenceAvailability? availability;
  final int priorityRank;

  String get sortKey => [
    source.name,
    code ?? '',
    classification?.name ?? '',
    coverage?.name ?? '',
    availability?.name ?? '',
    priorityRank.toString(),
  ].join('|');

  Map<String, Object?> toDeterministicMap() => {
    'source': source.name,
    'code': code,
    'classification': classification?.name,
    'coverage': coverage?.name,
    'availability': availability?.name,
    'priorityRank': priorityRank,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayGuidedFollowUpTrigger &&
          other.source == source &&
          other.code == code &&
          other.classification == classification &&
          other.coverage == coverage &&
          other.availability == availability &&
          other.priorityRank == priorityRank;

  @override
  int get hashCode => Object.hash(
    source,
    code,
    classification,
    coverage,
    availability,
    priorityRank,
  );
}
