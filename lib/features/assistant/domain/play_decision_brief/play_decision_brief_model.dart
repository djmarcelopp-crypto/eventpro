import 'play_decision_brief_coverage.dart';
import 'play_decision_brief_coverage_summary.dart';
import 'play_decision_brief_section.dart';
import 'play_decision_brief_section_kind.dart';

/// FEATURE-016 — immutable Decision Brief for one PLAY turn.
class PlayDecisionBrief {
  factory PlayDecisionBrief({
    required String id,
    required String messageId,
    required String? correlationId,
    required List<PlayDecisionBriefSection> sections,
    required PlayDecisionBriefCoverageSummary coverageSummary,
    required PlayDecisionBriefCoverage overallCoverage,
    required int duplicateItemsCollapsed,
  }) {
    final ordered = List<PlayDecisionBriefSection>.of(sections)
      ..sort((a, b) {
        final byOrder = a.displayOrder.compareTo(b.displayOrder);
        if (byOrder != 0) return byOrder;
        return a.id.compareTo(b.id);
      });
    return PlayDecisionBrief._(
      id: id,
      messageId: messageId,
      correlationId: correlationId,
      sections: List.unmodifiable(ordered),
      coverageSummary: coverageSummary,
      overallCoverage: overallCoverage,
      duplicateItemsCollapsed: duplicateItemsCollapsed,
    );
  }

  const PlayDecisionBrief._({
    required this.id,
    required this.messageId,
    required this.correlationId,
    required this.sections,
    required this.coverageSummary,
    required this.overallCoverage,
    required this.duplicateItemsCollapsed,
  });

  final String id;
  final String messageId;
  final String? correlationId;
  final List<PlayDecisionBriefSection> sections;
  final PlayDecisionBriefCoverageSummary coverageSummary;
  final PlayDecisionBriefCoverage overallCoverage;
  final int duplicateItemsCollapsed;

  /// Semantic items only — coverage summary is excluded.
  int get itemCount {
    var n = 0;
    for (final s in sections) {
      if (s.kind == PlayDecisionBriefSectionKind.evidenceCoverage) continue;
      n += s.items.length;
    }
    return n;
  }

  int get evidenceRefCount {
    var n = 0;
    for (final s in sections) {
      for (final i in s.items) {
        n += i.evidenceRefs.length;
      }
    }
    return n;
  }

  bool get empty => itemCount == 0;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'messageId': messageId,
    'hasCorrelationId': correlationId != null,
    'sectionCount': sections.length,
    'itemCount': itemCount,
    'evidenceRefCount': evidenceRefCount,
    'duplicateItemsCollapsed': duplicateItemsCollapsed,
    'overallCoverage': overallCoverage.name,
    'coverageSummary': coverageSummary.toDeterministicMap(),
    'empty': empty,
    'sections': sections.map((s) => s.toDeterministicMap()).toList(),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayDecisionBrief &&
          other.id == id &&
          other.messageId == messageId &&
          other.correlationId == correlationId &&
          other.coverageSummary == coverageSummary &&
          other.overallCoverage == overallCoverage &&
          other.duplicateItemsCollapsed == duplicateItemsCollapsed &&
          _eq(other.sections, sections);

  @override
  int get hashCode => Object.hash(
    id,
    messageId,
    correlationId,
    coverageSummary,
    overallCoverage,
    duplicateItemsCollapsed,
    Object.hashAll(sections),
  );
}

bool _eq(List<PlayDecisionBriefSection> a, List<PlayDecisionBriefSection> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
