import 'context_status.dart';

/// CP-4 — human-readable operational context summary.
class ContextSummary {
  const ContextSummary({
    required this.message,
    required this.status,
    this.activeGoalLabel,
    this.activeDraftLabel,
    this.pendingCount = 0,
  });

  final String message;
  final ContextStatus status;
  final String? activeGoalLabel;
  final String? activeDraftLabel;
  final int pendingCount;

  Map<String, Object?> toDeterministicMap() => {
    'message': message,
    'status': status.labelPt,
    'activeGoal': activeGoalLabel,
    'activeDraft': activeDraftLabel,
    'pendingCount': pendingCount,
    'persists': false,
    'executes': false,
  };
}
