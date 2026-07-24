import 'safe_action_policy.dart';
import 'safe_action_status.dart';

/// CP-4 — request ready for confirmation / future executor (never auto-runs).
class SafeActionRequest {
  const SafeActionRequest({
    required this.actionId,
    required this.origin,
    required this.requestedOperation,
    required this.affectedEntities,
    required this.requiresConfirmation,
    required this.validationResult,
    required this.createdAt,
    this.status = SafeActionRequestStatus.waitingConfirmation,
    this.planId,
    this.draftId,
    this.explanationId,
  });

  final String actionId;
  final String origin;
  final String requestedOperation;
  final List<String> affectedEntities;
  final bool requiresConfirmation;
  final SafeActionPolicyResult validationResult;
  final DateTime createdAt;
  final SafeActionRequestStatus status;
  final String? planId;
  final String? draftId;
  final String? explanationId;

  SafeActionRequest copyWith({
    SafeActionRequestStatus? status,
    SafeActionPolicyResult? validationResult,
  }) {
    return SafeActionRequest(
      actionId: actionId,
      origin: origin,
      requestedOperation: requestedOperation,
      affectedEntities: affectedEntities,
      requiresConfirmation: requiresConfirmation,
      validationResult: validationResult ?? this.validationResult,
      createdAt: createdAt,
      status: status ?? this.status,
      planId: planId,
      draftId: draftId,
      explanationId: explanationId,
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'actionId': actionId,
    'origin': origin,
    'requestedOperation': requestedOperation,
    'affectedEntities': affectedEntities,
    'requiresConfirmation': requiresConfirmation,
    'validationResult': validationResult.toDeterministicMap(),
    'createdAt': createdAt.toUtc().toIso8601String(),
    'status': status.labelPt,
    'planId': planId,
    'draftId': draftId,
    'explanationId': explanationId,
    'executes': false,
    'persists': false,
  };
}
