import 'play_authorized_local_execution_policy.dart';
import 'play_authorized_local_execution_stable_digest.dart';
import 'play_authorized_local_execution_types.dart';

/// FEATURE-024 — immutable execution plan (material ids only).
class PlayAuthorizedLocalExecutionPlan {
  factory PlayAuthorizedLocalExecutionPlan({
    required String messageId,
    required String envelopeId,
    required String leaseId,
    required String receiptId,
    required int consentGeneration,
    required PlayAuthorizedLocalDestinationKind destinationKind,
    required int entryCount,
    required int contextScalarCount,
    required int instructionScalarCount,
  }) {
    if (messageId.trim().isEmpty || messageId.trim() != messageId) {
      throw ArgumentError.value(messageId, 'messageId');
    }
    final material =
        '$messageId|$envelopeId|$leaseId|$receiptId|$consentGeneration|'
        '${destinationKind.name}|$entryCount|$contextScalarCount|'
        '$instructionScalarCount|'
        '${PlayAuthorizedLocalExecutionPolicy.executionPolicyVersion}|'
        '${PlayAuthorizedLocalExecutionPolicy.requestAdapterVersion}|'
        '${PlayAuthorizedLocalExecutionPolicy.providerId}|'
        '${PlayAuthorizedLocalExecutionPolicy.modelId}';
    return PlayAuthorizedLocalExecutionPlan._(
      id: 'paep|${playAuthorizedLocalStableDigest(material)}',
      messageId: messageId,
      envelopeId: envelopeId,
      leaseId: leaseId,
      receiptId: receiptId,
      consentGeneration: consentGeneration,
      destinationKind: destinationKind,
      entryCount: entryCount,
      contextScalarCount: contextScalarCount,
      instructionScalarCount: instructionScalarCount,
      executionPolicyVersion:
          PlayAuthorizedLocalExecutionPolicy.executionPolicyVersion,
      requestAdapterVersion:
          PlayAuthorizedLocalExecutionPolicy.requestAdapterVersion,
      providerId: PlayAuthorizedLocalExecutionPolicy.providerId,
      modelId: PlayAuthorizedLocalExecutionPolicy.modelId,
    );
  }

  const PlayAuthorizedLocalExecutionPlan._({
    required this.id,
    required this.messageId,
    required this.envelopeId,
    required this.leaseId,
    required this.receiptId,
    required this.consentGeneration,
    required this.destinationKind,
    required this.entryCount,
    required this.contextScalarCount,
    required this.instructionScalarCount,
    required this.executionPolicyVersion,
    required this.requestAdapterVersion,
    required this.providerId,
    required this.modelId,
  });

  final String id;
  final String messageId;
  final String envelopeId;
  final String leaseId;
  final String receiptId;
  final int consentGeneration;
  final PlayAuthorizedLocalDestinationKind destinationKind;
  final int entryCount;
  final int contextScalarCount;
  final int instructionScalarCount;
  final int executionPolicyVersion;
  final int requestAdapterVersion;
  final String providerId;
  final String modelId;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'hasMessageId': true,
    'envelopeId': envelopeId,
    'leaseId': leaseId,
    'receiptId': receiptId,
    'consentGeneration': consentGeneration,
    'destinationKind': destinationKind.name,
    'entryCount': entryCount,
    'contextScalarCount': contextScalarCount,
    'instructionScalarCount': instructionScalarCount,
    'executionPolicyVersion': executionPolicyVersion,
    'requestAdapterVersion': requestAdapterVersion,
    'providerId': providerId,
    'modelId': modelId,
    'causesTransmission': PlayAuthorizedLocalExecutionPolicy.causesTransmission,
    'invokesProvider': PlayAuthorizedLocalExecutionPolicy.invokesProvider,
    'consumesConsent': PlayAuthorizedLocalExecutionPolicy.consumesConsent,
    'persistsOutput': PlayAuthorizedLocalExecutionPolicy.persistsOutput,
    'contentIsUntrustedModelOutput':
        PlayAuthorizedLocalExecutionPolicy.contentIsUntrustedModelOutput,
  };
}
