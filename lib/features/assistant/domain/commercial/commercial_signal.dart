import 'commercial_signal_type.dart';

/// FEATURE-001 — detected commercial signal (interpret only).
class CommercialSignal {
  const CommercialSignal({
    required this.signalId,
    required this.type,
    required this.description,
    required this.confidence,
    required this.detectedAt,
  });

  final String signalId;
  final CommercialSignalType type;
  final String description;
  final double confidence;
  final DateTime detectedAt;

  Map<String, Object?> toDeterministicMap() => {
    'signalId': signalId,
    'type': type.labelPt,
    'description': description,
    'confidence': confidence,
    'detectedAt': detectedAt.toUtc().toIso8601String(),
    'executes': false,
  };
}
