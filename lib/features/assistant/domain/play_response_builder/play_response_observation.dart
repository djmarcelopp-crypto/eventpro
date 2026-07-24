/// FEATURE-014 — counters (never logs message content or evidence text).
class PlayResponseObservation {
  const PlayResponseObservation({
    required this.timestamp,
    required this.responsesComposed,
    required this.sectionsComposed,
    required this.itemsComposed,
    required this.evidenceRefsLinked,
    required this.duplicateItemsCollapsed,
    required this.limitedResponses,
    required this.emptyBlueprints,
    required this.compositionFallbacks,
    this.durationMs,
    this.statusLabel,
  });

  final DateTime timestamp;
  final int responsesComposed;
  final int sectionsComposed;
  final int itemsComposed;
  final int evidenceRefsLinked;
  final int duplicateItemsCollapsed;
  final int limitedResponses;
  final int emptyBlueprints;
  final int compositionFallbacks;
  final int? durationMs;
  final String? statusLabel;

  Map<String, Object?> toDeterministicMap() => {
    'responsesComposed': responsesComposed,
    'sectionsComposed': sectionsComposed,
    'itemsComposed': itemsComposed,
    'evidenceRefsLinked': evidenceRefsLinked,
    'duplicateItemsCollapsed': duplicateItemsCollapsed,
    'limitedResponses': limitedResponses,
    'emptyBlueprints': emptyBlueprints,
    'compositionFallbacks': compositionFallbacks,
    'duration': durationMs,
    'statusLabel': statusLabel,
    'logsMessageContent': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class PlayResponseBuilderObserver {
  void record(PlayResponseObservation observation);
}

class NoopPlayResponseBuilderObserver implements PlayResponseBuilderObserver {
  const NoopPlayResponseBuilderObserver();

  @override
  void record(PlayResponseObservation observation) {}
}

class CollectingPlayResponseBuilderObserver
    implements PlayResponseBuilderObserver {
  CollectingPlayResponseBuilderObserver();

  final List<PlayResponseObservation> records = [];

  @override
  void record(PlayResponseObservation observation) {
    records.add(observation);
  }
}
