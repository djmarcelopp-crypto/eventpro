import 'play_ai_authorization_lease.dart';
import 'play_consented_request_policy.dart';
import 'play_consented_request_segment.dart';
import 'play_consented_request_stable_digest.dart';
import 'play_consented_request_types.dart';

/// FEATURE-023 — consented request envelope (in-memory only; factory-canonical).
class PlayConsentedRequestEnvelope {
  factory PlayConsentedRequestEnvelope({
    required PlayAiAuthorizationLease lease,
    required List<PlayConsentedRequestSegment> segments,
    required bool hasLimitations,
  }) {
    if (segments.isEmpty) {
      throw ArgumentError('segments must be non-empty');
    }

    PlayConsentedRequestSegment? trusted;
    final contexts = <PlayConsentedRequestSegment>[];
    final seenIds = <String>{};

    for (final s in segments) {
      if (!seenIds.add(s.id)) {
        throw ArgumentError('duplicate segment id: ${s.id}');
      }
      switch (s.segmentKind) {
        case PlayConsentedRequestSegmentKind.trustedInstruction:
          if (trusted != null) {
            throw ArgumentError('exactly one trustedInstruction required');
          }
          trusted = s;
        case PlayConsentedRequestSegmentKind.untrustedContextEntry:
          contexts.add(s);
      }
    }

    if (trusted == null) {
      throw ArgumentError('exactly one trustedInstruction required');
    }
    if (contexts.isEmpty) {
      throw ArgumentError('at least one untrustedContextEntry required');
    }

    // FEATURE-021 order: kind ASC → support DESC → segmentId ASC.
    contexts.sort((a, b) {
      final byKind = a.entryKind!.sortRank.compareTo(b.entryKind!.sortRank);
      if (byKind != 0) return byKind;
      final bySup = b.support!.conservativeRank.compareTo(
        a.support!.conservativeRank,
      );
      if (bySup != 0) return bySup;
      return a.id.compareTo(b.id);
    });

    final list = <PlayConsentedRequestSegment>[trusted, ...contexts];

    // entryCount derived from untrusted segments — never trusted from caller.
    final entryCount = contexts.length;
    if (entryCount > PlayConsentedRequestPolicy.maxEntries) {
      throw ArgumentError(
        'entryCount must be ≤ ${PlayConsentedRequestPolicy.maxEntries}',
      );
    }

    var derivedLimitations = hasLimitations;
    var instructionScalars = 0;
    var contextScalars = 0;
    for (final s in list) {
      if (s.segmentKind == PlayConsentedRequestSegmentKind.trustedInstruction) {
        instructionScalars += s.scalarCount;
      } else {
        contextScalars += s.scalarCount;
        if (s.scalarCount > PlayConsentedRequestPolicy.maxScalarsPerEntry) {
          throw ArgumentError(
            'per-entry scalars must be ≤ '
            '${PlayConsentedRequestPolicy.maxScalarsPerEntry}',
          );
        }
        if (s.entryKind == PlayConsentedRequestProjectedEntryKind.limitation) {
          derivedLimitations = true;
        }
        if (s.truncated) {
          derivedLimitations = true;
        }
      }
    }
    if (contextScalars > PlayConsentedRequestPolicy.maxContextScalars) {
      throw ArgumentError(
        'contextScalars must be ≤ '
        '${PlayConsentedRequestPolicy.maxContextScalars}',
      );
    }
    final total = instructionScalars + contextScalars;
    final orderedIds = list.map((s) => s.id).toList();
    final material =
        '${lease.id}|${PlayConsentedRequestPolicy.purpose.name}|'
        '${PlayConsentedRequestPolicy.requestPolicyVersion}|'
        '${PlayConsentedRequestPolicy.instructionCatalogVersion}|'
        '${orderedIds.join(',')}|'
        '$instructionScalars|$contextScalars|$total|'
        '$entryCount|${derivedLimitations ? 1 : 0}';
    return PlayConsentedRequestEnvelope._(
      id: 'pcre|${playConsentedRequestStableDigest(material)}',
      leaseId: lease.id,
      purpose: PlayConsentedRequestPolicy.purpose,
      requestPolicyVersion: PlayConsentedRequestPolicy.requestPolicyVersion,
      instructionCatalogVersion:
          PlayConsentedRequestPolicy.instructionCatalogVersion,
      segments: List.unmodifiable(list),
      instructionScalarCount: instructionScalars,
      contextScalarCount: contextScalars,
      totalScalarCount: total,
      entryCount: entryCount,
      hasLimitations: derivedLimitations,
    );
  }

  const PlayConsentedRequestEnvelope._({
    required this.id,
    required this.leaseId,
    required this.purpose,
    required this.requestPolicyVersion,
    required this.instructionCatalogVersion,
    required this.segments,
    required this.instructionScalarCount,
    required this.contextScalarCount,
    required this.totalScalarCount,
    required this.entryCount,
    required this.hasLimitations,
  });

  final String id;
  final String leaseId;
  final PlayConsentedRequestPurpose purpose;
  final int requestPolicyVersion;
  final int instructionCatalogVersion;
  final List<PlayConsentedRequestSegment> segments;
  final int instructionScalarCount;
  final int contextScalarCount;
  final int totalScalarCount;
  final int entryCount;
  final bool hasLimitations;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'leaseId': leaseId,
    'purpose': purpose.name,
    'requestPolicyVersion': requestPolicyVersion,
    'instructionCatalogVersion': instructionCatalogVersion,
    'orderedSegmentIds': segments.map((s) => s.id).toList(),
    'segmentCount': segments.length,
    'instructionScalarCount': instructionScalarCount,
    'contextScalarCount': contextScalarCount,
    'totalScalarCount': totalScalarCount,
    'entryCount': entryCount,
    'hasLimitations': hasLimitations,
    'segments': segments.map((s) => s.toDeterministicMap()).toList(),
    'causesTransmission': false,
    'invokesProvider': false,
    'consumesConsent': false,
    'persistsEnvelope': false,
  };
}
