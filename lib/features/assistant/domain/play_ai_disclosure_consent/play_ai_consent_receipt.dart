import 'play_ai_consent_policy.dart';
import 'play_ai_consent_stable_digest.dart';
import 'play_ai_consent_types.dart';

/// FEATURE-022 — ephemeral consent receipt (no timestamp / no persistence).
class PlayAiConsentReceipt {
  factory PlayAiConsentReceipt({
    required String messageId,
    required String? correlationId,
    required String packId,
    required String disclosureId,
    required String destinationId,
    required int budgetVersion,
    required int consentGeneration,
    required PlayAiConsentDecision decision,
  }) {
    if (messageId.trim().isEmpty || messageId.trim() != messageId) {
      throw ArgumentError.value(
        messageId,
        'messageId',
        'non-empty without outer whitespace',
      );
    }
    if (!_isPrefixedHex16(disclosureId, 'paim|')) {
      throw ArgumentError.value(disclosureId, 'disclosureId', 'paim|<hex16>');
    }
    if (!_isPrefixedHex16(destinationId, 'paid|')) {
      throw ArgumentError.value(destinationId, 'destinationId', 'paid|<hex16>');
    }
    if (!_isPrefixedHex16(packId, 'pgcp|')) {
      throw ArgumentError.value(packId, 'packId', 'pgcp|<hex16>');
    }
    if (consentGeneration < 0) {
      throw ArgumentError.value(
        consentGeneration,
        'consentGeneration',
        'must be >= 0',
      );
    }
    if (budgetVersion < 1) {
      throw ArgumentError.value(budgetVersion, 'budgetVersion', 'must be >= 1');
    }
    final remainingUses = switch (decision) {
      PlayAiConsentDecision.grantedOnce => 1,
      PlayAiConsentDecision.denied ||
      PlayAiConsentDecision.revoked ||
      PlayAiConsentDecision.invalidated ||
      PlayAiConsentDecision.consumed => 0,
    };
    final corr = correlationId ?? '';
    final material =
        '$messageId|$corr|$packId|$disclosureId|$destinationId|'
        '${PlayAiConsentPolicy.policyVersion}|$budgetVersion|'
        '$consentGeneration|${decision.name}|$remainingUses';
    return PlayAiConsentReceipt._(
      id: 'paic|${playAiConsentStableDigest(material)}',
      messageId: messageId,
      correlationId: correlationId,
      packId: packId,
      disclosureId: disclosureId,
      destinationId: destinationId,
      policyVersion: PlayAiConsentPolicy.policyVersion,
      budgetVersion: budgetVersion,
      consentGeneration: consentGeneration,
      decision: decision,
      remainingUses: remainingUses,
    );
  }

  const PlayAiConsentReceipt._({
    required this.id,
    required this.messageId,
    required this.correlationId,
    required this.packId,
    required this.disclosureId,
    required this.destinationId,
    required this.policyVersion,
    required this.budgetVersion,
    required this.consentGeneration,
    required this.decision,
    required this.remainingUses,
  });

  final String id;
  final String messageId;
  final String? correlationId;
  final String packId;
  final String disclosureId;
  final String destinationId;
  final int policyVersion;
  final int budgetVersion;
  final int consentGeneration;
  final PlayAiConsentDecision decision;
  final int remainingUses;

  bool get isGrantedActive =>
      decision == PlayAiConsentDecision.grantedOnce && remainingUses == 1;

  /// FEATURE-024 — consumed authorization (not re-invokable without new grant).
  bool get isConsumed =>
      decision == PlayAiConsentDecision.consumed && remainingUses == 0;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'hasMessageId': true,
    'hasCorrelationId': correlationId != null && correlationId!.isNotEmpty,
    'packId': packId,
    'disclosureId': disclosureId,
    'destinationId': destinationId,
    'policyVersion': policyVersion,
    'budgetVersion': budgetVersion,
    'consentGeneration': consentGeneration,
    'decision': decision.name,
    'remainingUses': remainingUses,
    'causesTransmission': false,
    'invokesProvider': false,
  };

  static bool _isPrefixedHex16(String value, String prefix) {
    if (!value.startsWith(prefix)) return false;
    return isPlayAiConsentHex16(value.substring(prefix.length));
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is PlayAiConsentReceipt && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
