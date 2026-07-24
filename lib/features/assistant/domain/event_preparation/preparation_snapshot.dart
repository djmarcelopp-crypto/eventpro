import 'preparation_checklist.dart';
import 'preparation_issue.dart';
import 'preparation_readiness.dart';
import 'preparation_recommendation.dart';
import 'preparation_summary.dart';

/// FEATURE-008 — consolidated Ready Check snapshot (read-only).
class PreparationSnapshot {
  const PreparationSnapshot({
    required this.eventLabel,
    required this.checklist,
    required this.issues,
    required this.recommendations,
    required this.readiness,
    required this.summary,
    required this.generatedAt,
  });

  final String? eventLabel;
  final PreparationChecklist checklist;
  final List<PreparationIssue> issues;
  final List<PreparationRecommendation> recommendations;
  final PreparationReadiness readiness;
  final PreparationSummary summary;
  final DateTime generatedAt;

  Map<String, Object?> toDeterministicMap() => {
    'eventLabel': eventLabel,
    'checklist': checklist.toDeterministicMap(),
    'issues': issues.length,
    'recommendations': recommendations.length,
    'readiness': readiness.toDeterministicMap(),
    'summary': summary.toDeterministicMap(),
    'generatedAt': generatedAt.toUtc().toIso8601String(),
    'executes': false,
    'persists': false,
    'altersChecklist': false,
    'changesPhase': false,
    'approvesEvent': false,
    'createsTask': false,
    'sendsMessage': false,
    'movesWorkflow': false,
    'firesSafeAction': false,
    'altersErp': false,
  };
}
