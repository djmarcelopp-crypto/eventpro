/// FEATURE-005 — known progress dimensions (never invents missing %).
class EventProgress {
  const EventProgress({
    required this.overallPercent,
    required this.planningPercent,
    required this.checklistPercent,
    required this.commercialPercent,
    required this.operationalPercent,
    required this.proposalPercent,
    required this.basis,
  });

  final int overallPercent;
  final int planningPercent;
  final int checklistPercent;
  final int commercialPercent;
  final int operationalPercent;
  final int proposalPercent;
  final List<String> basis;

  Map<String, Object?> toDeterministicMap() => {
    'overallPercent': overallPercent,
    'planningPercent': planningPercent,
    'checklistPercent': checklistPercent,
    'commercialPercent': commercialPercent,
    'operationalPercent': operationalPercent,
    'proposalPercent': proposalPercent,
    'basis': basis,
  };
}
