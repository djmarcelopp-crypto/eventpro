import 'play_authorized_local_execution_stable_digest.dart';
import 'play_authorized_local_execution_types.dart';

/// FEATURE-024 — consent projection (no FEATURE-022 imports).
class PlayAuthorizedLocalExecutionConsentProjection {
  factory PlayAuthorizedLocalExecutionConsentProjection({
    required String receiptId,
    required String messageId,
    required String packId,
    required String disclosureId,
    required String destinationId,
    required String decisionName,
    required int remainingUses,
    required int consentGeneration,
    required int policyVersion,
    required int budgetVersion,
    required PlayAuthorizedLocalDestinationKind destinationKind,
    String? correlationId,
  }) {
    final msg = messageId.trim();
    if (msg.isEmpty || msg != messageId) {
      throw ArgumentError.value(messageId, 'messageId');
    }
    if (!_pref(receiptId, 'paic|')) {
      throw ArgumentError.value(receiptId, 'receiptId');
    }
    if (!_pref(packId, 'pgcp|')) {
      throw ArgumentError.value(packId, 'packId');
    }
    if (!_pref(disclosureId, 'paim|')) {
      throw ArgumentError.value(disclosureId, 'disclosureId');
    }
    if (!_pref(destinationId, 'paid|')) {
      throw ArgumentError.value(destinationId, 'destinationId');
    }
    if (remainingUses < 0 || consentGeneration < 0) {
      throw ArgumentError('counters must be non-negative');
    }
    if (policyVersion < 1 || budgetVersion < 1) {
      throw ArgumentError('versions must be >= 1');
    }
    return PlayAuthorizedLocalExecutionConsentProjection._(
      receiptId: receiptId,
      messageId: msg,
      packId: packId,
      disclosureId: disclosureId,
      destinationId: destinationId,
      correlationId: correlationId,
      decisionName: decisionName,
      remainingUses: remainingUses,
      consentGeneration: consentGeneration,
      policyVersion: policyVersion,
      budgetVersion: budgetVersion,
      destinationKind: destinationKind,
    );
  }

  const PlayAuthorizedLocalExecutionConsentProjection._({
    required this.receiptId,
    required this.messageId,
    required this.packId,
    required this.disclosureId,
    required this.destinationId,
    required this.decisionName,
    required this.remainingUses,
    required this.consentGeneration,
    required this.policyVersion,
    required this.budgetVersion,
    required this.destinationKind,
    this.correlationId,
  });

  final String receiptId;
  final String messageId;
  final String packId;
  final String disclosureId;
  final String destinationId;
  final String? correlationId;
  final String decisionName;
  final int remainingUses;
  final int consentGeneration;
  final int policyVersion;
  final int budgetVersion;
  final PlayAuthorizedLocalDestinationKind destinationKind;

  bool get isStructurallyGrantedActive =>
      decisionName == 'grantedOnce' && remainingUses == 1;

  Map<String, Object?> toDeterministicMap() => {
    'receiptId': receiptId,
    'hasMessageId': true,
    'packId': packId,
    'disclosureId': disclosureId,
    'destinationId': destinationId,
    'hasCorrelationId': correlationId != null && correlationId!.isNotEmpty,
    'decisionName': decisionName,
    'remainingUses': remainingUses,
    'consentGeneration': consentGeneration,
    'policyVersion': policyVersion,
    'budgetVersion': budgetVersion,
    'destinationKind': destinationKind.name,
  };

  static bool _pref(String value, String prefix) {
    if (!value.startsWith(prefix)) return false;
    return isPlayAuthorizedLocalHex16(value.substring(prefix.length));
  }
}
