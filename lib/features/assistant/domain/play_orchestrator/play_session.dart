import 'play_session_status.dart';

/// FEATURE-010 — one PLAY orchestration session (immutable snapshot fields).
class PlaySession {
  const PlaySession({
    required this.id,
    required this.startedAt,
    required this.status,
    this.intentId,
    this.planId,
    this.completedAt,
  });

  final String id;
  final DateTime startedAt;
  final PlaySessionStatus status;
  final String? intentId;
  final String? planId;
  final DateTime? completedAt;

  PlaySession copyWith({
    PlaySessionStatus? status,
    String? intentId,
    String? planId,
    DateTime? completedAt,
  }) => PlaySession(
    id: id,
    startedAt: startedAt,
    status: status ?? this.status,
    intentId: intentId ?? this.intentId,
    planId: planId ?? this.planId,
    completedAt: completedAt ?? this.completedAt,
  );

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'startedAt': startedAt.toUtc().toIso8601String(),
    'status': status.labelPt,
    'intentId': intentId,
    'planId': planId,
    'completedAt': completedAt?.toUtc().toIso8601String(),
    'executesActions': false,
  };
}
