import 'play_authorized_local_execution_stable_digest.dart';
import 'play_authorized_local_execution_types.dart';

/// FEATURE-024 — one untrusted context entry projected from 023.
class PlayAuthorizedLocalUntrustedEntry {
  factory PlayAuthorizedLocalUntrustedEntry({
    required int index,
    required PlayAuthorizedLocalProjectedEntryKind kind,
    required PlayAuthorizedLocalProjectedSupport support,
    required bool truncated,
    required String contentDigest,
    required int scalarCount,
    required String text,
  }) {
    if (index < 0) throw ArgumentError.value(index, 'index');
    if (scalarCount < 0) throw ArgumentError.value(scalarCount, 'scalarCount');
    if (!RegExp(r'^[0-9a-f]{16}$').hasMatch(contentDigest)) {
      throw ArgumentError.value(contentDigest, 'contentDigest', 'hex16');
    }
    return PlayAuthorizedLocalUntrustedEntry._(
      index: index,
      kind: kind,
      support: support,
      truncated: truncated,
      contentDigest: contentDigest,
      scalarCount: scalarCount,
      text: text,
    );
  }

  const PlayAuthorizedLocalUntrustedEntry._({
    required this.index,
    required this.kind,
    required this.support,
    required this.truncated,
    required this.contentDigest,
    required this.scalarCount,
    required this.text,
  });

  final int index;
  final PlayAuthorizedLocalProjectedEntryKind kind;
  final PlayAuthorizedLocalProjectedSupport support;
  final bool truncated;
  final String contentDigest;
  final int scalarCount;
  final String text;

  Map<String, Object?> toDeterministicMap() => {
    'index': index,
    'kind': kind.name,
    'support': support.name,
    'truncated': truncated,
    'contentDigest': contentDigest,
    'scalarCount': scalarCount,
  };
}

/// FEATURE-024 — envelope projection (domain-local; no 023 imports).
class PlayAuthorizedLocalExecutionEnvelopeProjection {
  factory PlayAuthorizedLocalExecutionEnvelopeProjection({
    required String envelopeId,
    required String leaseId,
    required String trustedInstructionText,
    required int trustedInstructionScalarCount,
    required String trustedInstructionDigest,
    required List<PlayAuthorizedLocalUntrustedEntry> entries,
    required bool hasLimitations,
  }) {
    if (!_pref(envelopeId, 'pcre|')) {
      throw ArgumentError.value(envelopeId, 'envelopeId', 'pcre|<hex16>');
    }
    if (!_pref(leaseId, 'pcrl|')) {
      throw ArgumentError.value(leaseId, 'leaseId', 'pcrl|<hex16>');
    }
    if (trustedInstructionText.isEmpty) {
      throw ArgumentError('trustedInstructionText required');
    }
    if (!RegExp(r'^[0-9a-f]{16}$').hasMatch(trustedInstructionDigest)) {
      throw ArgumentError.value(
        trustedInstructionDigest,
        'trustedInstructionDigest',
        'hex16',
      );
    }
    if (entries.isEmpty) {
      throw ArgumentError('entries must be non-empty');
    }
    return PlayAuthorizedLocalExecutionEnvelopeProjection._(
      envelopeId: envelopeId,
      leaseId: leaseId,
      trustedInstructionText: trustedInstructionText,
      trustedInstructionScalarCount: trustedInstructionScalarCount,
      trustedInstructionDigest: trustedInstructionDigest,
      entries: List.unmodifiable(entries),
      hasLimitations: hasLimitations,
    );
  }

  const PlayAuthorizedLocalExecutionEnvelopeProjection._({
    required this.envelopeId,
    required this.leaseId,
    required this.trustedInstructionText,
    required this.trustedInstructionScalarCount,
    required this.trustedInstructionDigest,
    required this.entries,
    required this.hasLimitations,
  });

  final String envelopeId;
  final String leaseId;
  final String trustedInstructionText;
  final int trustedInstructionScalarCount;
  final String trustedInstructionDigest;
  final List<PlayAuthorizedLocalUntrustedEntry> entries;
  final bool hasLimitations;

  Map<String, Object?> toDeterministicMap() => {
    'envelopeId': envelopeId,
    'leaseId': leaseId,
    'trustedInstructionScalarCount': trustedInstructionScalarCount,
    'trustedInstructionDigest': trustedInstructionDigest,
    'entryCount': entries.length,
    'entries': entries.map((e) => e.toDeterministicMap()).toList(),
    'hasLimitations': hasLimitations,
  };

  static bool _pref(String value, String prefix) {
    if (!value.startsWith(prefix)) return false;
    return isPlayAuthorizedLocalHex16(value.substring(prefix.length));
  }
}
