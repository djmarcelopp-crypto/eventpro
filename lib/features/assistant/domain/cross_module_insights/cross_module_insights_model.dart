import 'cross_module_insight.dart';
import 'insight_group.dart';
import 'insight_source.dart';

/// FEATURE-013 — consolidated cross-module insights package.
class CrossModuleInsights {
  const CrossModuleInsights({
    required this.id,
    required this.generatedAt,
    required this.insights,
    required this.groups,
    required this.sourcesUsed,
    this.empty = false,
  });

  final String id;
  final DateTime generatedAt;
  final List<CrossModuleInsight> insights;
  final List<InsightGroup> groups;
  final List<InsightSource> sourcesUsed;
  final bool empty;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'generatedAt': generatedAt.toUtc().toIso8601String(),
    'insightCount': insights.length,
    'groupCount': groups.length,
    'sourcesUsed': sourcesUsed.map((s) => s.name).toList(),
    'empty': empty,
    'createsFact': false,
    'altersErp': false,
    'createsTask': false,
    'firesSafeAction': false,
  };
}
