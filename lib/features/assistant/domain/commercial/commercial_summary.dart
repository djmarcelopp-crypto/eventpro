import 'commercial_status.dart';

/// FEATURE-001 CP-07 — commercial summary for the user.
class CommercialSummary {
  const CommercialSummary({
    required this.overallSituation,
    required this.clientLabel,
    required this.eventLabel,
    required this.pendingCount,
    required this.riskCount,
    required this.opportunityCount,
    required this.nextAction,
    required this.nextContact,
    required this.opportunityLevel,
    this.generatedAt,
  });

  final String overallSituation;
  final String clientLabel;
  final String eventLabel;
  final int pendingCount;
  final int riskCount;
  final int opportunityCount;
  final String nextAction;
  final String nextContact;
  final CommercialStatus opportunityLevel;
  final DateTime? generatedAt;

  Map<String, Object?> toDeterministicMap() => {
    'overallSituation': overallSituation,
    'client': clientLabel,
    'event': eventLabel,
    'pending': pendingCount,
    'risks': riskCount,
    'opportunities': opportunityCount,
    'nextAction': nextAction,
    'nextContact': nextContact,
    'opportunityLevel': opportunityLevel.labelPt,
    'generatedAt': generatedAt?.toUtc().toIso8601String(),
    'executes': false,
    'persists': false,
    'createsDraft': false,
    'createsQuote': false,
  };
}
