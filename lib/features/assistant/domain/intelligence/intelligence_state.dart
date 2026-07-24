/// CP-5 — consolidated operational health.
enum OverallStatus { healthy, attention, warning, critical }

extension OverallStatusLabel on OverallStatus {
  String get labelPt => switch (this) {
    OverallStatus.healthy => 'HEALTHY',
    OverallStatus.attention => 'ATTENTION',
    OverallStatus.warning => 'WARNING',
    OverallStatus.critical => 'CRITICAL',
  };

  int get rank => switch (this) {
    OverallStatus.critical => 4,
    OverallStatus.warning => 3,
    OverallStatus.attention => 2,
    OverallStatus.healthy => 1,
  };
}

/// CP-4 — consolidated operational state (orchestrate only; never mutates).
class OperationalState {
  const OperationalState({
    required this.overallStatus,
    required this.workflowHealth,
    required this.sessionHealth,
    required this.riskLevel,
    required this.pendingActions,
    required this.criticalItems,
    required this.nextSuggestedStep,
    required this.confidence,
    required this.generatedAt,
    this.stateId,
    this.correlationId,
    this.sessionId,
    this.workflowId,
    this.headline,
  });

  final String? stateId;
  final String? correlationId;
  final String? sessionId;
  final String? workflowId;
  final OverallStatus overallStatus;
  final OverallStatus workflowHealth;
  final OverallStatus sessionHealth;
  final OverallStatus riskLevel;
  final int pendingActions;
  final int criticalItems;
  final String nextSuggestedStep;
  final double confidence;
  final DateTime generatedAt;

  /// Human-readable CP-11 style diagnostic line.
  final String? headline;

  Map<String, Object?> toDeterministicMap() => {
    'stateId': stateId,
    'correlationId': correlationId,
    'sessionId': sessionId,
    'workflowId': workflowId,
    'overallStatus': overallStatus.labelPt,
    'workflowHealth': workflowHealth.labelPt,
    'sessionHealth': sessionHealth.labelPt,
    'riskLevel': riskLevel.labelPt,
    'pendingActions': pendingActions,
    'criticalItems': criticalItems,
    'nextSuggestedStep': nextSuggestedStep,
    'confidence': confidence,
    'generatedAt': generatedAt.toUtc().toIso8601String(),
    'headline': headline,
    'executes': false,
    'persists': false,
    'altersWorkflow': false,
    'altersTimeline': false,
    'altersMemory': false,
    'createsDraft': false,
    'firesSafeAction': false,
  };
}
