import 'play_consented_request_envelope_model.dart';
import 'play_consented_request_policy.dart';
import 'play_consented_request_stable_digest.dart';

/// FEATURE-023 — ephemeral authorization lease (immutable; no stored isActive).
class PlayAiAuthorizationLease {
  factory PlayAiAuthorizationLease({
    required String receiptId,
    required String messageId,
    required String packId,
    required String disclosureId,
    required String destinationId,
    required int consentGeneration,
  }) {
    final msg = messageId.trim();
    if (msg.isEmpty || msg != messageId) {
      throw ArgumentError.value(
        messageId,
        'messageId',
        'non-empty canonical without outer whitespace',
      );
    }
    if (consentGeneration < 0) {
      throw ArgumentError.value(
        consentGeneration,
        'consentGeneration',
        'non-negative',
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
    final material =
        '$receiptId|$msg|$packId|$disclosureId|$destinationId|'
        '$consentGeneration|'
        '${PlayConsentedRequestPolicy.requestPolicyVersion}|'
        '${PlayConsentedRequestPolicy.instructionCatalogVersion}';
    return PlayAiAuthorizationLease._(
      id: 'pcrl|${playConsentedRequestStableDigest(material)}',
      receiptId: receiptId,
      messageId: msg,
      packId: packId,
      disclosureId: disclosureId,
      destinationId: destinationId,
      consentGeneration: consentGeneration,
      requestPolicyVersion: PlayConsentedRequestPolicy.requestPolicyVersion,
      instructionCatalogVersion:
          PlayConsentedRequestPolicy.instructionCatalogVersion,
    );
  }

  const PlayAiAuthorizationLease._({
    required this.id,
    required this.receiptId,
    required this.messageId,
    required this.packId,
    required this.disclosureId,
    required this.destinationId,
    required this.consentGeneration,
    required this.requestPolicyVersion,
    required this.instructionCatalogVersion,
  });

  final String id;
  final String receiptId;
  final String messageId;
  final String packId;
  final String disclosureId;
  final String destinationId;
  final int consentGeneration;
  final int requestPolicyVersion;
  final int instructionCatalogVersion;

  /// Pure validity check — no stored/mutable isActive flag.
  bool isValidFor({
    required String receiptId,
    required String messageId,
    required String packId,
    required String disclosureId,
    required String destinationId,
    required int consentGeneration,
    required int requestPolicyVersion,
    required int instructionCatalogVersion,
    PlayConsentedRequestEnvelope? envelope,
  }) {
    if (this.receiptId != receiptId) return false;
    if (this.messageId != messageId) return false;
    if (this.packId != packId) return false;
    if (this.disclosureId != disclosureId) return false;
    if (this.destinationId != destinationId) return false;
    if (this.consentGeneration != consentGeneration) return false;
    if (this.requestPolicyVersion != requestPolicyVersion) return false;
    if (this.instructionCatalogVersion != instructionCatalogVersion) {
      return false;
    }
    if (envelope != null && envelope.leaseId != id) return false;
    return true;
  }

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'receiptId': receiptId,
    'hasMessageId': true,
    'packId': packId,
    'disclosureId': disclosureId,
    'destinationId': destinationId,
    'consentGeneration': consentGeneration,
    'requestPolicyVersion': requestPolicyVersion,
    'instructionCatalogVersion': instructionCatalogVersion,
    'causesTransmission': false,
    'invokesProvider': false,
    'consumesConsent': false,
  };

  static bool _pref(String value, String prefix) {
    if (!value.startsWith(prefix)) return false;
    return isPlayConsentedRequestHex16(value.substring(prefix.length));
  }
}
