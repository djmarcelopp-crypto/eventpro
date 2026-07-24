/// FEATURE-002 — observability counters (never logs full content / bytes).
class MultimodalObservabilityRecord {
  const MultimodalObservabilityRecord({
    required this.timestamp,
    required this.inputsReceived,
    required this.imageInputs,
    required this.audioInputs,
    required this.transcriptInputs,
    required this.analysesGenerated,
    required this.observationsGenerated,
    required this.findingsGenerated,
    required this.requirementsGenerated,
    required this.risksGenerated,
    required this.unsupportedInputs,
    required this.confirmationsRequired,
    required this.failures,
    this.durationMs,
    this.tool,
  });

  final DateTime timestamp;
  final int inputsReceived;
  final int imageInputs;
  final int audioInputs;
  final int transcriptInputs;
  final int analysesGenerated;
  final int observationsGenerated;
  final int findingsGenerated;
  final int requirementsGenerated;
  final int risksGenerated;
  final int unsupportedInputs;
  final int confirmationsRequired;
  final int failures;
  final int? durationMs;
  final String? tool;

  Map<String, Object?> toDeterministicMap() => {
    'inputsReceived': inputsReceived,
    'imageInputs': imageInputs,
    'audioInputs': audioInputs,
    'transcriptInputs': transcriptInputs,
    'analysesGenerated': analysesGenerated,
    'observationsGenerated': observationsGenerated,
    'findingsGenerated': findingsGenerated,
    'requirementsGenerated': requirementsGenerated,
    'risksGenerated': risksGenerated,
    'unsupportedInputs': unsupportedInputs,
    'confirmationsRequired': confirmationsRequired,
    'failures': failures,
    'duration': durationMs,
    'tool': tool,
    'logsFullContent': false,
    'logsBytes': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class MultimodalObservability {
  void record(MultimodalObservabilityRecord observation);
}

class NoopMultimodalObservability implements MultimodalObservability {
  const NoopMultimodalObservability();

  @override
  void record(MultimodalObservabilityRecord observation) {}
}

class CollectingMultimodalObservability implements MultimodalObservability {
  CollectingMultimodalObservability();

  final List<MultimodalObservabilityRecord> records = [];

  @override
  void record(MultimodalObservabilityRecord observation) {
    records.add(observation);
  }
}
