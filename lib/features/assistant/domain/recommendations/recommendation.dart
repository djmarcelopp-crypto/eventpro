import 'recommendation_priority.dart';
import 'recommendation_reason.dart';
import 'recommendation_type.dart';

/// CP-3 — operational recommendation (suggest only; never mutates domains).
class Recommendation {
  const Recommendation({
    required this.recommendationId,
    required this.priority,
    required this.type,
    required this.title,
    required this.description,
    required this.reason,
    required this.source,
    required this.createdAt,
    this.correlationId,
    this.workflowId,
    this.sessionId,
    this.expiresAt,
    this.accepted = false,
    this.dismissed = false,
  });

  final String recommendationId;
  final String? correlationId;
  final String? workflowId;
  final String? sessionId;
  final RecommendationPriority priority;
  final RecommendationType type;
  final String title;
  final String description;
  final RecommendationReason reason;
  final String source;
  final DateTime createdAt;
  final DateTime? expiresAt;
  final bool accepted;
  final bool dismissed;

  bool get isPending => !accepted && !dismissed;

  bool isExpired([DateTime? at]) {
    final exp = expiresAt;
    if (exp == null) return false;
    return !(at ?? DateTime.now()).toUtc().isBefore(exp.toUtc());
  }

  Recommendation copyWith({
    bool? accepted,
    bool? dismissed,
    DateTime? expiresAt,
  }) {
    return Recommendation(
      recommendationId: recommendationId,
      correlationId: correlationId,
      workflowId: workflowId,
      sessionId: sessionId,
      priority: priority,
      type: type,
      title: title,
      description: description,
      reason: reason,
      source: source,
      createdAt: createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      accepted: accepted ?? this.accepted,
      dismissed: dismissed ?? this.dismissed,
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'recommendationId': recommendationId,
    'correlationId': correlationId,
    'workflowId': workflowId,
    'sessionId': sessionId,
    'priority': priority.labelPt,
    'type': type.labelPt,
    'title': title,
    'description': description,
    'reason': reason.toDeterministicMap(),
    'source': source,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'expiresAt': expiresAt?.toUtc().toIso8601String(),
    'accepted': accepted,
    'dismissed': dismissed,
    'executes': false,
    'persists': false,
    'altersWorkflow': false,
    'createsDraft': false,
  };
}
