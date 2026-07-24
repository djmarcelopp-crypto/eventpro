import 'insight_evidence.dart';
import 'insight_relationship.dart';
import 'insight_severity.dart';
import 'insight_source.dart';

/// FEATURE-013 — single cross-module insight (correlation only).
class CrossModuleInsight {
  const CrossModuleInsight({
    required this.id,
    required this.title,
    required this.description,
    required this.relationship,
    required this.severity,
    required this.evidences,
    required this.sources,
  });

  final String id;
  final String title;
  final String description;
  final InsightRelationship relationship;
  final InsightSeverity severity;
  final List<InsightEvidence> evidences;
  final List<InsightSource> sources;

  String get dedupeKey =>
      '${relationship.name}|${sources.map((s) => s.name).join("+")}|$title';

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'titleLength': title.length,
    'relationship': relationship.name,
    'severity': severity.labelPt,
    'evidenceCount': evidences.length,
    'sources': sources.map((s) => s.name).toList(),
    'createsFact': false,
    'mutatesSource': false,
  };
}
