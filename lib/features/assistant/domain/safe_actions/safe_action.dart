import 'safe_action_request.dart';
import 'safe_action_status.dart';
import 'safe_action_summary.dart';

/// Session-scoped orchestrated safe action ticket (in-memory only).
class SafeAction {
  const SafeAction({
    required this.request,
    required this.summary,
    required this.updatedAt,
  });

  final SafeActionRequest request;
  final SafeActionSummary summary;
  final DateTime updatedAt;

  String get actionId => request.actionId;
  SafeActionRequestStatus get status => request.status;

  SafeAction copyWith({
    SafeActionRequest? request,
    SafeActionSummary? summary,
    DateTime? updatedAt,
  }) {
    return SafeAction(
      request: request ?? this.request,
      summary: summary ?? this.summary,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'actionId': actionId,
    'status': status.labelPt,
    'request': request.toDeterministicMap(),
    'summary': summary.toDeterministicMap(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'executes': false,
    'persists': false,
  };
}
