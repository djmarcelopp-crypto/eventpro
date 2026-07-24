import 'safe_action_request.dart';
import 'safe_action_status.dart';

/// Compact human-readable orchestration summary.
class SafeActionSummary {
  const SafeActionSummary({
    required this.headline,
    required this.statusLabel,
    required this.pendingCount,
    required this.requiresConfirmation,
    this.actionId,
  });

  final String headline;
  final String statusLabel;
  final int pendingCount;
  final bool requiresConfirmation;
  final String? actionId;

  factory SafeActionSummary.fromRequest(
    SafeActionRequest request, {
    int pendingCount = 0,
  }) {
    return SafeActionSummary(
      headline:
          'Safe Action ${request.actionId}: ${request.requestedOperation}',
      statusLabel: request.status.labelPt,
      pendingCount: pendingCount,
      requiresConfirmation: request.requiresConfirmation,
      actionId: request.actionId,
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'headline': headline,
    'status': statusLabel,
    'pendingCount': pendingCount,
    'requiresConfirmation': requiresConfirmation,
    'actionId': actionId,
    'executes': false,
  };
}
