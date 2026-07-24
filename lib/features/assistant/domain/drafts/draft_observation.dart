/// CP-8 — draft observation (no execution / no persistence).
class DraftObservation {
  const DraftObservation({
    required this.timestamp,
    required this.draftType,
    required this.validationResult,
    required this.missingFields,
    required this.confirmationRequired,
    this.durationMs,
    this.tool,
  });

  final DateTime timestamp;
  final String draftType;
  final String validationResult;
  final List<String> missingFields;
  final bool confirmationRequired;
  final int? durationMs;
  final String? tool;

  Map<String, Object?> toDeterministicMap() => {
    'draftType': draftType,
    'validationResult': validationResult,
    'missingFields': missingFields,
    'confirmationRequired': confirmationRequired,
    'duration': durationMs,
    'tool': tool,
    'executes': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class DraftObserver {
  void record(DraftObservation observation);
}

class NoopDraftObserver implements DraftObserver {
  const NoopDraftObserver();

  @override
  void record(DraftObservation observation) {}
}

class CollectingDraftObserver implements DraftObserver {
  CollectingDraftObserver();

  final List<DraftObservation> records = [];

  @override
  void record(DraftObservation observation) {
    records.add(observation);
  }
}
