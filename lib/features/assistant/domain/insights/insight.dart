import 'insight_severity.dart';
import 'insight_source.dart';
import 'insight_type.dart';

/// CP-3 — operational diagnostic insight (interpret only; never mutates domains).
class Insight {
  const Insight({
    required this.insightId,
    required this.type,
    required this.severity,
    required this.title,
    required this.description,
    required this.sources,
    required this.confidence,
    required this.createdAt,
    required this.updatedAt,
    this.correlationId,
    this.workflowId,
    this.sessionId,
    this.dismissed = false,
  });

  final String insightId;
  final String? correlationId;
  final String? workflowId;
  final String? sessionId;
  final InsightType type;
  final InsightSeverity severity;
  final String title;
  final String description;
  final List<InsightSource> sources;
  final double confidence;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool dismissed;

  bool get isActive => !dismissed;

  Insight copyWith({
    bool? dismissed,
    DateTime? updatedAt,
    String? title,
    String? description,
    InsightSeverity? severity,
    double? confidence,
    List<InsightSource>? sources,
  }) {
    return Insight(
      insightId: insightId,
      correlationId: correlationId,
      workflowId: workflowId,
      sessionId: sessionId,
      type: type,
      severity: severity ?? this.severity,
      title: title ?? this.title,
      description: description ?? this.description,
      sources: sources ?? this.sources,
      confidence: confidence ?? this.confidence,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      dismissed: dismissed ?? this.dismissed,
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'insightId': insightId,
    'correlationId': correlationId,
    'workflowId': workflowId,
    'sessionId': sessionId,
    'type': type.labelPt,
    'severity': severity.labelPt,
    'title': title,
    'description': description,
    'sources': sources.map((s) => s.toDeterministicMap()).toList(),
    'confidence': confidence,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'dismissed': dismissed,
    'executes': false,
    'persists': false,
    'recommends': false,
    'altersWorkflow': false,
    'altersTimeline': false,
    'altersMemory': false,
  };
}
