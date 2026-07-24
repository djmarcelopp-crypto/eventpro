/// INT-034 — operational insight kinds (diagnose only; never execute/recommend).
enum InsightType {
  workflowHealth,
  sessionHealth,
  memoryHealth,
  timelineHealth,
  riskAnalysis,
  progress,
  consistency,
  system,
}

extension InsightTypeLabel on InsightType {
  String get labelPt => switch (this) {
    InsightType.workflowHealth => 'WORKFLOW_HEALTH',
    InsightType.sessionHealth => 'SESSION_HEALTH',
    InsightType.memoryHealth => 'MEMORY_HEALTH',
    InsightType.timelineHealth => 'TIMELINE_HEALTH',
    InsightType.riskAnalysis => 'RISK_ANALYSIS',
    InsightType.progress => 'PROGRESS',
    InsightType.consistency => 'CONSISTENCY',
    InsightType.system => 'SYSTEM',
  };
}
