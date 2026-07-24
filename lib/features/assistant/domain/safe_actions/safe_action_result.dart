import 'safe_action_request.dart';
import 'safe_action_status.dart';

/// Outcome of an orchestration transition (approve/reject/expire) — not ERP write.
class SafeActionResult {
  const SafeActionResult({
    required this.actionId,
    required this.status,
    required this.message,
    required this.at,
    this.request,
  });

  final String actionId;
  final SafeActionRequestStatus status;
  final String message;
  final DateTime at;
  final SafeActionRequest? request;

  Map<String, Object?> toDeterministicMap() => {
    'actionId': actionId,
    'status': status.labelPt,
    'message': message,
    'at': at.toUtc().toIso8601String(),
    'request': request?.toDeterministicMap(),
    'executes': false,
    'persists': false,
  };
}
