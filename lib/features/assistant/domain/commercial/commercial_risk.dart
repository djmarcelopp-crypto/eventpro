import 'commercial_risk_type.dart';
import 'commercial_status.dart';

/// FEATURE-001 CP-04 — commercial risk (diagnose only; never remediates).
class CommercialRisk {
  const CommercialRisk({
    required this.riskId,
    required this.type,
    required this.severity,
    required this.confidence,
    required this.description,
    this.relatedWorkflow = const [],
    this.relatedMemory = const [],
  });

  final String riskId;
  final CommercialRiskType type;
  final CommercialRiskSeverity severity;
  final double confidence;
  final String description;
  final List<String> relatedWorkflow;
  final List<String> relatedMemory;

  Map<String, Object?> toDeterministicMap() => {
    'riskId': riskId,
    'type': type.labelPt,
    'severity': severity.labelPt,
    'confidence': confidence,
    'description': description,
    'relatedWorkflow': relatedWorkflow,
    'relatedMemory': relatedMemory,
    'executes': false,
    'createsDraft': false,
  };
}
