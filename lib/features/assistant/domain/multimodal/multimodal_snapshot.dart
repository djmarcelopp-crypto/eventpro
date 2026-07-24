import 'multimodal_analysis.dart';
import 'multimodal_finding.dart';
import 'multimodal_input.dart';
import 'multimodal_observation.dart';
import 'multimodal_requirement.dart';
import 'multimodal_risk.dart';
import 'multimodal_summary.dart';

/// FEATURE-002 — consolidated multimodal snapshot (in-memory only).
class MultimodalSnapshot {
  const MultimodalSnapshot({
    required this.inputs,
    required this.analyses,
    required this.observations,
    required this.findings,
    required this.requirements,
    required this.risks,
    required this.criticalItems,
    required this.pendingConfirmations,
    required this.limitations,
    required this.summary,
    required this.generatedAt,
  });

  final List<MultimodalInput> inputs;
  final List<MultimodalAnalysis> analyses;
  final List<MultimodalObservation> observations;
  final List<MultimodalFinding> findings;
  final List<MultimodalRequirement> requirements;
  final List<MultimodalRisk> risks;
  final List<String> criticalItems;
  final List<String> pendingConfirmations;
  final List<String> limitations;
  final MultimodalSummary summary;
  final DateTime generatedAt;

  Map<String, Object?> toDeterministicMap() => {
    'inputs': inputs.length,
    'analyses': analyses.length,
    'observations': observations.length,
    'findings': findings.length,
    'requirements': requirements.length,
    'risks': risks.length,
    'criticalItems': criticalItems,
    'pendingConfirmations': pendingConfirmations,
    'limitations': limitations,
    'summary': summary.toDeterministicMap(),
    'generatedAt': generatedAt.toUtc().toIso8601String(),
    'persists': false,
    'writesContext': false,
    'writesMemory': false,
    'writesWorkflow': false,
    'writesTimeline': false,
  };
}
