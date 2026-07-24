import 'executive_conflict.dart';
import 'executive_insight.dart';
import 'executive_opportunity.dart';
import 'executive_priority.dart';
import 'executive_recommendation.dart';
import 'executive_risk.dart';
import 'executive_summary.dart';

/// FEATURE-009 — Decision Center snapshot (read-only consolidation).
class EventBrainSnapshot {
  const EventBrainSnapshot({
    required this.summary,
    required this.insights,
    required this.priorities,
    required this.risks,
    required this.conflicts,
    required this.opportunities,
    required this.recommendations,
    required this.generatedAt,
    this.sourcesConsulted = const [],
  });

  final ExecutiveSummary summary;
  final List<ExecutiveInsight> insights;
  final List<ExecutivePriority> priorities;
  final List<ExecutiveRisk> risks;
  final List<ExecutiveConflict> conflicts;
  final List<ExecutiveOpportunity> opportunities;
  final List<ExecutiveRecommendation> recommendations;
  final DateTime generatedAt;
  final List<String> sourcesConsulted;

  Map<String, Object?> toDeterministicMap() => {
    'summary': summary.toDeterministicMap(),
    'insights': insights.length,
    'priorities': priorities.length,
    'risks': risks.length,
    'conflicts': conflicts.length,
    'opportunities': opportunities.length,
    'recommendations': recommendations.length,
    'sourcesConsulted': sourcesConsulted,
    'generatedAt': generatedAt.toUtc().toIso8601String(),
    'executes': false,
    'persists': false,
    'altersErp': false,
    'createsTask': false,
    'movesAgenda': false,
    'movesWorkflow': false,
    'changesPhase': false,
    'createsQuote': false,
    'approvesEvent': false,
    'firesSafeAction': false,
  };
}
