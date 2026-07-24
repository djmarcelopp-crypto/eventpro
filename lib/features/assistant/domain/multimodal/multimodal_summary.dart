import 'multimodal_confidence.dart';

/// FEATURE-002 — human-readable multimodal summary.
class MultimodalSummary {
  const MultimodalSummary({
    required this.overallStatus,
    required this.totalInputs,
    required this.imageInputs,
    required this.audioInputs,
    required this.transcriptInputs,
    required this.observationCount,
    required this.requirementCount,
    required this.riskCount,
    required this.criticalRiskCount,
    required this.pendingConfirmationCount,
    required this.mainFindings,
    required this.limitations,
    required this.nextSuggestedStep,
    required this.confidence,
    required this.generatedAt,
  });

  final String overallStatus;
  final int totalInputs;
  final int imageInputs;
  final int audioInputs;
  final int transcriptInputs;
  final int observationCount;
  final int requirementCount;
  final int riskCount;
  final int criticalRiskCount;
  final int pendingConfirmationCount;
  final List<String> mainFindings;
  final List<String> limitations;
  final String nextSuggestedStep;
  final MultimodalConfidence confidence;
  final DateTime generatedAt;

  Map<String, Object?> toDeterministicMap() => {
    'overallStatus': overallStatus,
    'totalInputs': totalInputs,
    'imageInputs': imageInputs,
    'audioInputs': audioInputs,
    'transcriptInputs': transcriptInputs,
    'observationCount': observationCount,
    'requirementCount': requirementCount,
    'riskCount': riskCount,
    'criticalRiskCount': criticalRiskCount,
    'pendingConfirmationCount': pendingConfirmationCount,
    'mainFindings': mainFindings,
    'limitations': limitations,
    'nextSuggestedStep': nextSuggestedStep,
    'confidence': confidence.toDeterministicMap(),
    'generatedAt': generatedAt.toUtc().toIso8601String(),
    'executes': false,
    'feedsBudgetAutomatically': false,
  };
}
