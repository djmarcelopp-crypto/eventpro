import 'intelligence_state.dart';

/// CP-6 — human-readable operational intelligence summary.
class IntelligenceSummary {
  const IntelligenceSummary({
    required this.overallStatusLabel,
    required this.workflowLabel,
    required this.sessionLabel,
    required this.criticalMemories,
    required this.criticalRecommendations,
    required this.criticalInsights,
    required this.pendingCount,
    required this.nextStepLabel,
    this.headline,
  });

  final String overallStatusLabel;
  final String workflowLabel;
  final String sessionLabel;
  final int criticalMemories;
  final int criticalRecommendations;
  final int criticalInsights;
  final int pendingCount;
  final String nextStepLabel;
  final String? headline;

  factory IntelligenceSummary.fromState(
    OperationalState state, {
    int criticalMemories = 0,
    int criticalRecommendations = 0,
    int criticalInsights = 0,
  }) {
    return IntelligenceSummary(
      overallStatusLabel: state.overallStatus.labelPt,
      workflowLabel: state.workflowHealth.labelPt,
      sessionLabel: state.sessionHealth.labelPt,
      criticalMemories: criticalMemories,
      criticalRecommendations: criticalRecommendations,
      criticalInsights: criticalInsights,
      pendingCount: state.pendingActions,
      nextStepLabel: state.nextSuggestedStep,
      headline: state.headline,
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'status': overallStatusLabel,
    'workflow': workflowLabel,
    'session': sessionLabel,
    'criticalMemories': criticalMemories,
    'criticalRecommendations': criticalRecommendations,
    'criticalInsights': criticalInsights,
    'pending': pendingCount,
    'nextStep': nextStepLabel,
    'headline': headline,
    'executes': false,
    'persists': false,
  };
}
