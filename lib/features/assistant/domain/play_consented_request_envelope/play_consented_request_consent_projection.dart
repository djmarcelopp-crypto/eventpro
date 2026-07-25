import 'play_consented_request_stable_digest.dart';
import 'play_consented_request_types.dart';

/// FEATURE-023 — consent projection (no derived eligibility booleans as fields).
class PlayConsentedRequestConsentProjection {
  factory PlayConsentedRequestConsentProjection({
    required String receiptId,
    required String messageId,
    required String packId,
    required String disclosureId,
    required String destinationId,
    required PlayConsentedRequestDecision decision,
    required int remainingUses,
    required int consentGeneration,
    required int policyVersion,
    required int budgetVersion,
    required PlayConsentedRequestDestinationKind destinationKind,
    String? correlationId,
  }) {
    final msg = messageId.trim();
    if (msg.isEmpty || msg != messageId) {
      throw ArgumentError.value(
        messageId,
        'messageId',
        'non-empty without outer whitespace',
      );
    }
    if (!_pref(receiptId, 'paic|')) {
      throw ArgumentError.value(receiptId, 'receiptId', 'paic|<hex16>');
    }
    if (!_pref(packId, 'pgcp|')) {
      throw ArgumentError.value(packId, 'packId', 'pgcp|<hex16>');
    }
    if (!_pref(disclosureId, 'paim|')) {
      throw ArgumentError.value(disclosureId, 'disclosureId', 'paim|<hex16>');
    }
    if (!_pref(destinationId, 'paid|')) {
      throw ArgumentError.value(destinationId, 'destinationId', 'paid|<hex16>');
    }
    if (remainingUses < 0 || consentGeneration < 0) {
      throw ArgumentError('counters must be non-negative');
    }
    if (policyVersion < 1 || budgetVersion < 1) {
      throw ArgumentError('versions must be >= 1');
    }
    String? corr;
    if (correlationId != null) {
      final c = correlationId.trim();
      if (c.isEmpty || c != correlationId) {
        throw ArgumentError.value(
          correlationId,
          'correlationId',
          'canonical non-empty without outer whitespace',
        );
      }
      corr = c;
    }
    return PlayConsentedRequestConsentProjection._(
      receiptId: receiptId,
      messageId: msg,
      packId: packId,
      disclosureId: disclosureId,
      destinationId: destinationId,
      correlationId: corr,
      decision: decision,
      remainingUses: remainingUses,
      consentGeneration: consentGeneration,
      policyVersion: policyVersion,
      budgetVersion: budgetVersion,
      destinationKind: destinationKind,
    );
  }

  const PlayConsentedRequestConsentProjection._({
    required this.receiptId,
    required this.messageId,
    required this.packId,
    required this.disclosureId,
    required this.destinationId,
    required this.decision,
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
  final PlayConsentedRequestDecision decision;
  final int remainingUses;
  final int consentGeneration;
  final int policyVersion;
  final int budgetVersion;
  final PlayConsentedRequestDestinationKind destinationKind;

  /// Derived — not a public constructor field.
  bool get isStructurallyGrantedActive =>
      decision == PlayConsentedRequestDecision.grantedOnce &&
      remainingUses == 1;

  /// FEATURE-024 — consumed consent projection (not grant-active).
  bool get isStructurallyConsumed =>
      decision == PlayConsentedRequestDecision.consumed && remainingUses == 0;

  /// Derived — remoteProvider ineligible in catalog v1.
  bool get isDestinationEligible =>
      destinationKind == PlayConsentedRequestDestinationKind.localMock ||
      destinationKind == PlayConsentedRequestDestinationKind.onDevice;

  Map<String, Object?> toDeterministicMap() => {
    'receiptId': receiptId,
    'hasMessageId': true,
    'packId': packId,
    'disclosureId': disclosureId,
    'destinationId': destinationId,
    'hasCorrelationId': correlationId != null && correlationId!.isNotEmpty,
    'decision': decision.name,
    'remainingUses': remainingUses,
    'consentGeneration': consentGeneration,
    'policyVersion': policyVersion,
    'budgetVersion': budgetVersion,
    'destinationKind': destinationKind.name,
  };

  static bool _pref(String value, String prefix) {
    if (!value.startsWith(prefix)) return false;
    return isPlayConsentedRequestHex16(value.substring(prefix.length));
  }
}
