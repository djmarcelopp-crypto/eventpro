import 'play_decision_brief_coverage.dart';
import 'play_decision_brief_evidence_ref.dart';
import 'play_decision_brief_section_kind.dart';

/// FEATURE-016 — one semantic Decision Brief item (immutable).
class PlayDecisionBriefItem {
  factory PlayDecisionBriefItem({
    required String id,
    required String title,
    required String originType,
    required String originId,
    required PlayDecisionBriefCoverage coverage,
    required PlayDecisionBriefSectionKind sectionKind,
    required int sortRank,
    required int relevanceRank,
    String? severityLabel,
    DateTime? recencyAt,
    List<PlayDecisionBriefEvidenceRef> evidenceRefs = const [],
  }) {
    return PlayDecisionBriefItem._(
      id: id,
      title: title,
      originType: originType,
      originId: originId,
      coverage: coverage,
      sectionKind: sectionKind,
      sortRank: sortRank,
      relevanceRank: relevanceRank,
      severityLabel: severityLabel,
      recencyAt: recencyAt?.toUtc(),
      evidenceRefs: List.unmodifiable(
        List<PlayDecisionBriefEvidenceRef>.of(evidenceRefs),
      ),
    );
  }

  const PlayDecisionBriefItem._({
    required this.id,
    required this.title,
    required this.originType,
    required this.originId,
    required this.coverage,
    required this.sectionKind,
    required this.sortRank,
    required this.relevanceRank,
    this.severityLabel,
    this.recencyAt,
    this.evidenceRefs = const [],
  });

  final String id;
  final String title;
  final String originType;
  final String originId;
  final PlayDecisionBriefCoverage coverage;
  final PlayDecisionBriefSectionKind sectionKind;
  final int sortRank;
  final int relevanceRank;
  final String? severityLabel;
  final DateTime? recencyAt;
  final List<PlayDecisionBriefEvidenceRef> evidenceRefs;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'titleLength': title.length,
    'originType': originType,
    'originIdLength': originId.length,
    'coverage': coverage.name,
    'sectionKind': sectionKind.name,
    'sortRank': sortRank,
    'relevanceRank': relevanceRank,
    'hasSeverityLabel': severityLabel != null,
    'hasRecencyAt': recencyAt != null,
    'evidenceRefCount': evidenceRefs.length,
    'evidenceRefs': evidenceRefs.map((r) => r.toDeterministicMap()).toList(),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayDecisionBriefItem &&
          other.id == id &&
          other.title == title &&
          other.originType == originType &&
          other.originId == originId &&
          other.coverage == coverage &&
          other.sectionKind == sectionKind &&
          other.sortRank == sortRank &&
          other.relevanceRank == relevanceRank &&
          other.severityLabel == severityLabel &&
          other.recencyAt == recencyAt &&
          _eqRefs(other.evidenceRefs, evidenceRefs);

  @override
  int get hashCode => Object.hash(
    id,
    title,
    originType,
    originId,
    coverage,
    sectionKind,
    sortRank,
    relevanceRank,
    severityLabel,
    recencyAt,
    Object.hashAll(evidenceRefs),
  );
}

bool _eqRefs(
  List<PlayDecisionBriefEvidenceRef> a,
  List<PlayDecisionBriefEvidenceRef> b,
) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
