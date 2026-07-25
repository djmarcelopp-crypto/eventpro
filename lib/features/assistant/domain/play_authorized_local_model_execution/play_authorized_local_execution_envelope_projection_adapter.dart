import '../play_consented_request_envelope/play_ai_authorization_lease.dart';
import '../play_consented_request_envelope/play_consented_request_envelope_model.dart';
import '../play_consented_request_envelope/play_consented_request_types.dart';
import 'play_authorized_local_execution_envelope_projection.dart';
import 'play_authorized_local_execution_types.dart';

/// FEATURE-024 — sole adapter allowed to import FEATURE-023 envelope models.
class PlayAuthorizedLocalExecutionEnvelopeProjectionAdapter {
  const PlayAuthorizedLocalExecutionEnvelopeProjectionAdapter();

  PlayAuthorizedLocalExecutionEnvelopeProjection? project({
    required PlayConsentedRequestEnvelope? envelope,
    required PlayAiAuthorizationLease? lease,
  }) {
    if (envelope == null || lease == null) return null;
    if (envelope.leaseId != lease.id) return null;

    String? trustedText;
    String? trustedDigest;
    var trustedScalars = 0;
    final entries = <PlayAuthorizedLocalUntrustedEntry>[];
    var idx = 0;
    for (final s in envelope.segments) {
      switch (s.segmentKind) {
        case PlayConsentedRequestSegmentKind.trustedInstruction:
          trustedText = s.text;
          trustedDigest = s.instructionDigest;
          trustedScalars = s.scalarCount;
        case PlayConsentedRequestSegmentKind.untrustedContextEntry:
          entries.add(
            PlayAuthorizedLocalUntrustedEntry(
              index: idx,
              kind: _mapKind(s.entryKind!),
              support: _mapSupport(s.support!),
              truncated: s.truncated,
              contentDigest: s.contentDigest!,
              scalarCount: s.scalarCount,
              text: s.text,
            ),
          );
          idx++;
      }
    }
    if (trustedText == null || trustedDigest == null || entries.isEmpty) {
      return null;
    }
    return PlayAuthorizedLocalExecutionEnvelopeProjection(
      envelopeId: envelope.id,
      leaseId: lease.id,
      trustedInstructionText: trustedText,
      trustedInstructionScalarCount: trustedScalars,
      trustedInstructionDigest: trustedDigest,
      entries: entries,
      hasLimitations: envelope.hasLimitations,
    );
  }

  static PlayAuthorizedLocalProjectedEntryKind _mapKind(
    PlayConsentedRequestProjectedEntryKind k,
  ) => switch (k) {
    PlayConsentedRequestProjectedEntryKind.limitation =>
      PlayAuthorizedLocalProjectedEntryKind.limitation,
    PlayConsentedRequestProjectedEntryKind.continuity =>
      PlayAuthorizedLocalProjectedEntryKind.continuity,
    PlayConsentedRequestProjectedEntryKind.responseFact =>
      PlayAuthorizedLocalProjectedEntryKind.responseFact,
    PlayConsentedRequestProjectedEntryKind.evidenceFact =>
      PlayAuthorizedLocalProjectedEntryKind.evidenceFact,
    PlayConsentedRequestProjectedEntryKind.correlation =>
      PlayAuthorizedLocalProjectedEntryKind.correlation,
    PlayConsentedRequestProjectedEntryKind.decision =>
      PlayAuthorizedLocalProjectedEntryKind.decision,
  };

  static PlayAuthorizedLocalProjectedSupport _mapSupport(
    PlayConsentedRequestProjectedSupport s,
  ) => switch (s) {
    PlayConsentedRequestProjectedSupport.supported =>
      PlayAuthorizedLocalProjectedSupport.supported,
    PlayConsentedRequestProjectedSupport.partiallySupported =>
      PlayAuthorizedLocalProjectedSupport.partiallySupported,
    PlayConsentedRequestProjectedSupport.structuralOnly =>
      PlayAuthorizedLocalProjectedSupport.structuralOnly,
  };
}
