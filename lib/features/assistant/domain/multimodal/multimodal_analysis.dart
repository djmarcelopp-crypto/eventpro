import 'multimodal_finding.dart';
import 'multimodal_input.dart';
import 'multimodal_input_type.dart';
import 'multimodal_observation.dart';
import 'multimodal_requirement.dart';
import 'multimodal_risk.dart';

/// FEATURE-002 — analysis lifecycle status.
enum MultimodalAnalysisStatus {
  pending,
  analyzed,
  needsConfirmation,
  unsupported,
  failed,
}

extension MultimodalAnalysisStatusLabel on MultimodalAnalysisStatus {
  String get labelPt => switch (this) {
    MultimodalAnalysisStatus.pending => 'PENDING',
    MultimodalAnalysisStatus.analyzed => 'ANALYZED',
    MultimodalAnalysisStatus.needsConfirmation => 'NEEDS_CONFIRMATION',
    MultimodalAnalysisStatus.unsupported => 'UNSUPPORTED',
    MultimodalAnalysisStatus.failed => 'FAILED',
  };
}

/// Immutable multimodal analysis result.
class MultimodalAnalysis {
  const MultimodalAnalysis({
    required this.id,
    required this.input,
    required this.observations,
    required this.findings,
    required this.requirements,
    required this.risks,
    required this.limitations,
    required this.status,
    required this.generatedAt,
  });

  final String id;
  final MultimodalInput input;
  final List<MultimodalObservation> observations;
  final List<MultimodalFinding> findings;
  final List<MultimodalRequirement> requirements;
  final List<MultimodalRisk> risks;
  final List<String> limitations;
  final MultimodalAnalysisStatus status;
  final DateTime generatedAt;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'inputId': input.id,
    'inputType': input.type.labelPt,
    'observations': observations.length,
    'findings': findings.length,
    'requirements': requirements.length,
    'risks': risks.length,
    'limitations': limitations,
    'status': status.labelPt,
    'generatedAt': generatedAt.toUtc().toIso8601String(),
    'correlationId': input.correlationId,
    'interpretsRealMedia': false,
    'executes': false,
    'persists': false,
    'writesContext': false,
    'writesMemory': false,
  };
}
