import 'memory_priority.dart';
import 'memory_type.dart';

/// CP-3 — consolidated operational memory entry (in-memory only).
class MemoryEntry {
  const MemoryEntry({
    required this.memoryId,
    required this.type,
    required this.priority,
    required this.summary,
    required this.createdAt,
    required this.updatedAt,
    this.correlationId,
    this.workflowId,
    this.sessionId,
    this.payload = const {},
    this.expiresAt,
  });

  final String memoryId;
  final String? correlationId;
  final String? workflowId;
  final String? sessionId;
  final MemoryType type;
  final MemoryPriority priority;
  final String summary;
  final Map<String, Object?> payload;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? expiresAt;

  bool isExpired([DateTime? at]) {
    final exp = expiresAt;
    if (exp == null) return false;
    return !(at ?? DateTime.now()).toUtc().isBefore(exp.toUtc());
  }

  MemoryEntry copyWith({
    MemoryPriority? priority,
    String? summary,
    Map<String, Object?>? payload,
    DateTime? updatedAt,
    DateTime? expiresAt,
    bool clearExpires = false,
  }) {
    return MemoryEntry(
      memoryId: memoryId,
      correlationId: correlationId,
      workflowId: workflowId,
      sessionId: sessionId,
      type: type,
      priority: priority ?? this.priority,
      summary: summary ?? this.summary,
      payload: payload ?? this.payload,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      expiresAt: clearExpires ? null : (expiresAt ?? this.expiresAt),
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'memoryId': memoryId,
    'correlationId': correlationId,
    'workflowId': workflowId,
    'sessionId': sessionId,
    'type': type.labelPt,
    'priority': priority.labelPt,
    'summary': summary,
    'payload': payload,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'expiresAt': expiresAt?.toUtc().toIso8601String(),
    'executes': false,
    'persists': false,
    'replacesTimeline': false,
    'replacesContext': false,
  };
}
