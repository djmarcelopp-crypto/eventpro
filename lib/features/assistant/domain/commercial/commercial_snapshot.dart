import '../insights/insight.dart';
import '../recommendations/recommendation.dart';
import 'commercial_context.dart';
import 'commercial_opportunity.dart';
import 'commercial_risk.dart';
import 'commercial_signal.dart';
import 'commercial_summary.dart';

/// FEATURE-001 CP-06 — consolidated commercial snapshot (read-only).
class CommercialSnapshot {
  const CommercialSnapshot({
    required this.context,
    required this.signals,
    required this.risks,
    required this.opportunities,
    required this.recommendations,
    required this.insights,
    required this.summary,
    required this.generatedAt,
  });

  final CommercialContext context;
  final List<CommercialSignal> signals;
  final List<CommercialRisk> risks;
  final List<CommercialOpportunity> opportunities;
  final List<Recommendation> recommendations;
  final List<Insight> insights;
  final CommercialSummary summary;
  final DateTime generatedAt;

  Map<String, Object?> toDeterministicMap() => {
    'context': context.toDeterministicMap(),
    'signals': signals.length,
    'risks': risks.length,
    'opportunities': opportunities.length,
    'recommendations': recommendations.length,
    'insights': insights.length,
    'summary': summary.toDeterministicMap(),
    'generatedAt': generatedAt.toUtc().toIso8601String(),
    'executes': false,
    'persists': false,
    'createsDraft': false,
    'createsQuote': false,
    'createsContract': false,
    'firesSafeAction': false,
    'altersErp': false,
  };
}
