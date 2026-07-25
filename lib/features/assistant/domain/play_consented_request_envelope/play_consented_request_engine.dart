import 'play_ai_authorization_lease.dart';
import 'play_consented_request_consent_projection.dart';
import 'play_consented_request_envelope_model.dart';
import 'play_consented_request_input.dart';
import 'play_consented_request_pack_projection.dart';
import 'play_consented_request_segment.dart';
import 'play_consented_request_types.dart';

/// FEATURE-023 — pure prepare engine (stateless; no lease store).
class LocalPlayConsentedRequestEngine {
  const LocalPlayConsentedRequestEngine();

  PlayConsentedRequestEnginePrepare prepare(PlayConsentedRequestInput input) {
    final pack = input.packProjection;
    if (pack == null ||
        !pack.projectedPackStatus.isUsable ||
        pack.empty ||
        pack.externalTransmissionAllowed) {
      return const PlayConsentedRequestEnginePrepare(
        status: PlayConsentedRequestStatus.prerequisitesUnavailable,
      );
    }

    final consent = input.consentProjection;
    if (consent == null) {
      return const PlayConsentedRequestEnginePrepare(
        status: PlayConsentedRequestStatus.consentRequired,
      );
    }

    if (!consent.isStructurallyGrantedActive ||
        consent.consentGeneration != input.activeConsentGeneration) {
      return const PlayConsentedRequestEnginePrepare(
        status: PlayConsentedRequestStatus.consentRequired,
      );
    }

    if (input.playMessageId != consent.messageId ||
        pack.playMessageId != consent.messageId ||
        pack.packId != consent.packId) {
      return const PlayConsentedRequestEnginePrepare(
        status: PlayConsentedRequestStatus.prerequisitesUnavailable,
      );
    }

    final inCorr = input.correlationId;
    final packCorr = pack.correlationId;
    final consCorr = consent.correlationId;
    if (_bilateralConflict(inCorr, packCorr) ||
        _bilateralConflict(inCorr, consCorr) ||
        _bilateralConflict(packCorr, consCorr)) {
      return const PlayConsentedRequestEnginePrepare(
        status: PlayConsentedRequestStatus.prerequisitesUnavailable,
      );
    }

    // Fail-closed versions: only v1 known; pack ↔ consent must match.
    if (pack.policyVersion != 1 ||
        pack.budgetVersion != 1 ||
        consent.policyVersion != pack.policyVersion ||
        consent.budgetVersion != pack.budgetVersion) {
      return const PlayConsentedRequestEnginePrepare(
        status: PlayConsentedRequestStatus.prerequisitesUnavailable,
      );
    }

    if (!consent.isDestinationEligible) {
      return const PlayConsentedRequestEnginePrepare(
        status: PlayConsentedRequestStatus.destinationIneligible,
      );
    }

    final expected = _buildExpected(pack: pack, consent: consent);

    final existingLease = input.existingLease;
    final existingEnvelope = input.existingEnvelope;
    if (existingLease != null || existingEnvelope != null) {
      if (existingLease == null || existingEnvelope == null) {
        return const PlayConsentedRequestEnginePrepare(
          status: PlayConsentedRequestStatus.prerequisitesUnavailable,
        );
      }
      // Integral idempotency: only reuse when IDs match canonical rebuild.
      if (existingLease.id == expected.lease.id &&
          existingEnvelope.id == expected.envelope.id &&
          existingEnvelope.leaseId == expected.lease.id) {
        return PlayConsentedRequestEnginePrepare(
          status: PlayConsentedRequestStatus.alreadyPrepared,
          lease: existingLease,
          envelope: existingEnvelope,
        );
      }
      return const PlayConsentedRequestEnginePrepare(
        status: PlayConsentedRequestStatus.prerequisitesUnavailable,
      );
    }

    return PlayConsentedRequestEnginePrepare(
      status: PlayConsentedRequestStatus.prepared,
      lease: expected.lease,
      envelope: expected.envelope,
    );
  }

  static ({
    PlayAiAuthorizationLease lease,
    PlayConsentedRequestEnvelope envelope,
  })
  _buildExpected({
    required PlayConsentedRequestPackProjection pack,
    required PlayConsentedRequestConsentProjection consent,
  }) {
    final trusted = PlayConsentedRequestSegment.trustedInstruction();
    final context = <PlayConsentedRequestSegment>[];
    for (final e in pack.entries) {
      context.add(
        PlayConsentedRequestSegment.untrustedContext(
          entryKind: e.kind,
          support: e.support,
          text: e.text,
          truncated: e.truncated,
          opaqueSourceKeys: e.opaqueSourceKeys,
          opaqueEvidenceKeys: e.opaqueEvidenceKeys,
        ),
      );
    }
    // FEATURE-021 order: kind ASC → support DESC → segmentId.
    context.sort((a, b) {
      final ka = a.entryKind!.sortRank.compareTo(b.entryKind!.sortRank);
      if (ka != 0) return ka;
      final sa = b.support!.conservativeRank.compareTo(
        a.support!.conservativeRank,
      );
      if (sa != 0) return sa;
      return a.id.compareTo(b.id);
    });

    final lease = PlayAiAuthorizationLease(
      receiptId: consent.receiptId,
      messageId: consent.messageId,
      packId: consent.packId,
      disclosureId: consent.disclosureId,
      destinationId: consent.destinationId,
      consentGeneration: consent.consentGeneration,
    );
    final envelope = PlayConsentedRequestEnvelope(
      lease: lease,
      segments: [trusted, ...context],
      hasLimitations: pack.hasLimitations,
    );
    return (lease: lease, envelope: envelope);
  }

  static bool _bilateralConflict(String? a, String? b) {
    if (a == null || a.isEmpty || b == null || b.isEmpty) return false;
    return a != b;
  }
}

class PlayConsentedRequestEnginePrepare {
  const PlayConsentedRequestEnginePrepare({
    required this.status,
    this.lease,
    this.envelope,
  });

  final PlayConsentedRequestStatus status;
  final PlayAiAuthorizationLease? lease;
  final PlayConsentedRequestEnvelope? envelope;
}
