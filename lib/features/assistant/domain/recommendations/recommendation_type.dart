/// INT-033 — operational recommendation kinds (suggest only; never execute).
enum RecommendationType {
  nextStep,
  risk,
  reminder,
  optimization,
  followUp,
  missingInformation,
  waitingConfirmation,
  system,
}

extension RecommendationTypeLabel on RecommendationType {
  String get labelPt => switch (this) {
    RecommendationType.nextStep => 'NEXT_STEP',
    RecommendationType.risk => 'RISK',
    RecommendationType.reminder => 'REMINDER',
    RecommendationType.optimization => 'OPTIMIZATION',
    RecommendationType.followUp => 'FOLLOW_UP',
    RecommendationType.missingInformation => 'MISSING_INFORMATION',
    RecommendationType.waitingConfirmation => 'WAITING_CONFIRMATION',
    RecommendationType.system => 'SYSTEM',
  };
}
