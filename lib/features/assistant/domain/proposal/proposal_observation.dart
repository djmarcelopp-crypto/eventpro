/// FEATURE-004 — proposal UI/engine counters (never logs message content).
class ProposalObservation {
  const ProposalObservation({
    required this.timestamp,
    required this.proposalOpened,
    required this.proposalGenerated,
    required this.readinessCalculated,
    required this.checklistsViewed,
    required this.suggestionsViewed,
    this.durationMs,
    this.tool,
  });

  final DateTime timestamp;
  final int proposalOpened;
  final int proposalGenerated;
  final int readinessCalculated;
  final int checklistsViewed;
  final int suggestionsViewed;
  final int? durationMs;
  final String? tool;

  Map<String, Object?> toDeterministicMap() => {
    'proposalOpened': proposalOpened,
    'proposalGenerated': proposalGenerated,
    'readinessCalculated': readinessCalculated,
    'checklistsViewed': checklistsViewed,
    'suggestionsViewed': suggestionsViewed,
    'duration': durationMs,
    'tool': tool,
    'executes': false,
    'persists': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class ProposalObserver {
  void record(ProposalObservation observation);
}

class NoopProposalObserver implements ProposalObserver {
  const NoopProposalObserver();

  @override
  void record(ProposalObservation observation) {}
}

class CollectingProposalObserver implements ProposalObserver {
  CollectingProposalObserver();

  final List<ProposalObservation> records = [];

  @override
  void record(ProposalObservation observation) {
    records.add(observation);
  }
}
