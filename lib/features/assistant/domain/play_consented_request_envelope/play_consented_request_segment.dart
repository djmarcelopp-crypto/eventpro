import 'play_consented_request_pack_projection.dart';
import 'play_consented_request_policy.dart';
import 'play_consented_request_stable_digest.dart';
import 'play_consented_request_types.dart';

/// FEATURE-023 — one request segment (trusted instruction or untrusted entry).
class PlayConsentedRequestSegment {
  factory PlayConsentedRequestSegment.trustedInstruction() {
    final purpose = PlayConsentedRequestPolicy.purpose;
    final catalogVersion = PlayConsentedRequestPolicy.instructionCatalogVersion;
    final text = PlayConsentedRequestPolicy.instructionText;
    final digest = playConsentedRequestInstructionDigest(
      purposeName: purpose.name,
      instructionCatalogVersion: catalogVersion,
      catalogText: text,
    );
    final scalarCount = PlayConsentedRequestPolicy.instructionScalarCount;
    final material =
        '${PlayConsentedRequestSegmentKind.trustedInstruction.name}|'
        '${purpose.name}|$catalogVersion|$digest|$scalarCount';
    return PlayConsentedRequestSegment._(
      id: 'pcrs|${playConsentedRequestStableDigest(material)}',
      segmentKind: PlayConsentedRequestSegmentKind.trustedInstruction,
      purpose: purpose,
      instructionDigest: digest,
      contentDigest: null,
      entryKind: null,
      support: null,
      truncated: false,
      opaqueSourceKeys: const [],
      opaqueEvidenceKeys: const [],
      scalarCount: scalarCount,
      text: text,
    );
  }

  factory PlayConsentedRequestSegment.untrustedContext({
    required PlayConsentedRequestProjectedEntryKind entryKind,
    required PlayConsentedRequestProjectedSupport support,
    required String text,
    required bool truncated,
    required List<String> opaqueSourceKeys,
    required List<String> opaqueEvidenceKeys,
  }) {
    // Reuse projected-entry invariants (sanitizer equality + opaque keys).
    final projected = PlayConsentedRequestProjectedEntry(
      kind: entryKind,
      support: support,
      text: text,
      truncated: truncated,
      opaqueSourceKeys: opaqueSourceKeys,
      opaqueEvidenceKeys: opaqueEvidenceKeys,
    );
    final material =
        '${PlayConsentedRequestSegmentKind.untrustedContextEntry.name}|'
        '${projected.kind.name}|${projected.support.name}|'
        '${projected.contentDigest}|'
        '${projected.truncated ? 1 : 0}|'
        '${projected.opaqueSourceKeys.join(',')}|'
        '${projected.opaqueEvidenceKeys.join(',')}';
    return PlayConsentedRequestSegment._(
      id: 'pcrs|${playConsentedRequestStableDigest(material)}',
      segmentKind: PlayConsentedRequestSegmentKind.untrustedContextEntry,
      purpose: null,
      instructionDigest: null,
      contentDigest: projected.contentDigest,
      entryKind: projected.kind,
      support: projected.support,
      truncated: projected.truncated,
      opaqueSourceKeys: projected.opaqueSourceKeys,
      opaqueEvidenceKeys: projected.opaqueEvidenceKeys,
      scalarCount: projected.scalarCount,
      text: projected.text,
    );
  }

  const PlayConsentedRequestSegment._({
    required this.id,
    required this.segmentKind,
    required this.purpose,
    required this.instructionDigest,
    required this.contentDigest,
    required this.entryKind,
    required this.support,
    required this.truncated,
    required this.opaqueSourceKeys,
    required this.opaqueEvidenceKeys,
    required this.scalarCount,
    required this.text,
  });

  final String id;
  final PlayConsentedRequestSegmentKind segmentKind;
  final PlayConsentedRequestPurpose? purpose;
  final String? instructionDigest;
  final String? contentDigest;
  final PlayConsentedRequestProjectedEntryKind? entryKind;
  final PlayConsentedRequestProjectedSupport? support;
  final bool truncated;
  final List<String> opaqueSourceKeys;
  final List<String> opaqueEvidenceKeys;
  final int scalarCount;

  /// Exact text — never exposed in deterministic maps/debug.
  final String text;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'segmentKind': segmentKind.name,
    'purpose': purpose?.name,
    'instructionDigest': instructionDigest,
    'contentDigest': contentDigest,
    'entryKind': entryKind?.name,
    'support': support?.name,
    'truncated': truncated,
    'opaqueSourceKeys': opaqueSourceKeys,
    'opaqueEvidenceKeys': opaqueEvidenceKeys,
    'scalarCount': scalarCount,
    'textLength': text.length,
  };
}
