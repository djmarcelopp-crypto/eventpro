import 'cross_module_insight.dart';
import 'insight_relationship.dart';

/// FEATURE-013 — grouped insights by relationship theme.
class InsightGroup {
  const InsightGroup({
    required this.id,
    required this.relationship,
    required this.label,
    required this.insights,
  });

  final String id;
  final InsightRelationship relationship;
  final String label;
  final List<CrossModuleInsight> insights;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'relationship': relationship.name,
    'label': label,
    'insightCount': insights.length,
  };
}
