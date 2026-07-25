import 'play_consented_request_policy.dart';
import 'play_consented_request_stable_digest.dart';
import 'play_consented_request_types.dart';

/// One projected pack entry (exact text from 021 sanitizer; no re-sanitize).
class PlayConsentedRequestProjectedEntry {
  factory PlayConsentedRequestProjectedEntry({
    required PlayConsentedRequestProjectedEntryKind kind,
    required PlayConsentedRequestProjectedSupport support,
    required String text,
    required bool truncated,
    required List<String> opaqueSourceKeys,
    required List<String> opaqueEvidenceKeys,
  }) {
    if (text.isEmpty) {
      throw ArgumentError.value(text, 'text', 'non-empty');
    }
    _assertAlreadySanitizedNoExtraTruncation(text);
    final scalarCount = text.runes.length;
    if (scalarCount > PlayConsentedRequestPolicy.maxScalarsPerEntry) {
      throw ArgumentError.value(
        scalarCount,
        'scalarCount',
        'must be ≤ ${PlayConsentedRequestPolicy.maxScalarsPerEntry}',
      );
    }
    final src = playConsentedRequestCanonicalHexKeys(
      opaqueSourceKeys,
      fieldName: 'opaqueSourceKeys',
    );
    final ev = playConsentedRequestCanonicalHexKeys(
      opaqueEvidenceKeys,
      fieldName: 'opaqueEvidenceKeys',
    );
    return PlayConsentedRequestProjectedEntry._(
      kind: kind,
      support: support,
      text: text,
      contentDigest: playConsentedRequestContentDigest(text),
      scalarCount: scalarCount,
      truncated: truncated,
      opaqueSourceKeys: src,
      opaqueEvidenceKeys: ev,
    );
  }

  const PlayConsentedRequestProjectedEntry._({
    required this.kind,
    required this.support,
    required this.text,
    required this.contentDigest,
    required this.scalarCount,
    required this.truncated,
    required this.opaqueSourceKeys,
    required this.opaqueEvidenceKeys,
  });

  final PlayConsentedRequestProjectedEntryKind kind;
  final PlayConsentedRequestProjectedSupport support;
  final String text;
  final String contentDigest;
  final int scalarCount;
  final bool truncated;
  final List<String> opaqueSourceKeys;
  final List<String> opaqueEvidenceKeys;

  Map<String, Object?> toDeterministicMap() => {
    'kind': kind.name,
    'support': support.name,
    'contentDigest': contentDigest,
    'scalarCount': scalarCount,
    'textLength': text.length,
    'truncated': truncated,
    'opaqueSourceKeys': opaqueSourceKeys,
    'opaqueEvidenceKeys': opaqueEvidenceKeys,
  };

  /// Mirrors FEATURE-021 sanitizer equality without importing 021.
  static void _assertAlreadySanitizedNoExtraTruncation(String text) {
    final runes = <int>[];
    var material = false;
    for (final r in text.runes) {
      if (r == 0x00) {
        material = true;
        continue;
      }
      if (_isControl(r)) {
        material = true;
        continue;
      }
      if (_isWhitespace(r)) {
        if (runes.isEmpty || runes.last == 0x20) continue;
        runes.add(0x20);
      } else {
        runes.add(r);
      }
    }
    while (runes.isNotEmpty && runes.first == 0x20) {
      runes.removeAt(0);
    }
    while (runes.isNotEmpty && runes.last == 0x20) {
      runes.removeLast();
    }
    if (material) {
      throw ArgumentError.value(text, 'text', 'must not contain NUL/controls');
    }
    final sanitized = String.fromCharCodes(runes);
    if (sanitized != text) {
      throw ArgumentError.value(
        text,
        'text',
        'must already equal sanitizer output '
            '(no leading/trailing/uncollapsed whitespace)',
      );
    }
  }

  static bool _isControl(int r) {
    if (r >= 0x01 && r <= 0x08) return true;
    if (r >= 0x0E && r <= 0x1F) return true;
    if (r == 0x7F) return true;
    if (r >= 0x80 && r <= 0x9F) return true;
    return false;
  }

  static bool _isWhitespace(int r) =>
      r == 0x20 ||
      r == 0x09 ||
      r == 0x0A ||
      r == 0x0D ||
      r == 0x0B ||
      r == 0x0C;
}

/// FEATURE-023 — pack projection with exact entry text (derived counts).
class PlayConsentedRequestPackProjection {
  factory PlayConsentedRequestPackProjection({
    required String playMessageId,
    required String packId,
    required String integrityReportKey,
    required PlayConsentedRequestProjectedPackStatus projectedPackStatus,
    required int policyVersion,
    required int budgetVersion,
    required List<PlayConsentedRequestProjectedEntry> entries,
    String? correlationId,
  }) {
    final msg = playMessageId.trim();
    if (msg.isEmpty || msg != playMessageId) {
      throw ArgumentError.value(
        playMessageId,
        'playMessageId',
        'non-empty without outer whitespace',
      );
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
    if (!_prefHex(packId, 'pgcp|')) {
      throw ArgumentError.value(packId, 'packId', 'pgcp|<hex16>');
    }
    if (!isPlayConsentedRequestHex16(integrityReportKey)) {
      throw ArgumentError.value(
        integrityReportKey,
        'integrityReportKey',
        'hex16 only',
      );
    }
    if (policyVersion < 1 || budgetVersion < 1) {
      throw ArgumentError('policyVersion/budgetVersion must be >= 1');
    }
    final list = List<PlayConsentedRequestProjectedEntry>.from(entries);
    list.sort(_compareEntries);
    final entryCount = list.length;
    if (entryCount > PlayConsentedRequestPolicy.maxEntries) {
      throw ArgumentError(
        'entryCount must be ≤ ${PlayConsentedRequestPolicy.maxEntries}',
      );
    }
    var totalScalars = 0;
    var hasLimitations =
        projectedPackStatus ==
        PlayConsentedRequestProjectedPackStatus.readyWithLimitations;
    var hasTruncated = false;
    for (final e in list) {
      totalScalars += e.scalarCount;
      if (e.kind == PlayConsentedRequestProjectedEntryKind.limitation) {
        hasLimitations = true;
      }
      if (e.truncated) {
        hasTruncated = true;
        hasLimitations = true;
      }
    }
    if (totalScalars > PlayConsentedRequestPolicy.maxContextScalars) {
      throw ArgumentError(
        'totalScalars must be ≤ ${PlayConsentedRequestPolicy.maxContextScalars}',
      );
    }

    return PlayConsentedRequestPackProjection._(
      playMessageId: msg,
      correlationId: corr,
      packId: packId,
      integrityReportKey: integrityReportKey,
      projectedPackStatus: projectedPackStatus,
      policyVersion: policyVersion,
      budgetVersion: budgetVersion,
      entries: List.unmodifiable(list),
      entryCount: entryCount,
      totalScalars: totalScalars,
      hasLimitations: hasLimitations,
      hasTruncatedEntries: hasTruncated,
      externalTransmissionAllowed:
          PlayConsentedRequestPolicy.externalTransmissionAllowed,
    );
  }

  const PlayConsentedRequestPackProjection._({
    required this.playMessageId,
    required this.packId,
    required this.integrityReportKey,
    required this.projectedPackStatus,
    required this.policyVersion,
    required this.budgetVersion,
    required this.entries,
    required this.entryCount,
    required this.totalScalars,
    required this.hasLimitations,
    required this.hasTruncatedEntries,
    required this.externalTransmissionAllowed,
    this.correlationId,
  });

  final String playMessageId;
  final String? correlationId;
  final String packId;
  final String integrityReportKey;
  final PlayConsentedRequestProjectedPackStatus projectedPackStatus;
  final int policyVersion;
  final int budgetVersion;
  final List<PlayConsentedRequestProjectedEntry> entries;
  final int entryCount;
  final int totalScalars;
  final bool hasLimitations;
  final bool hasTruncatedEntries;
  final bool externalTransmissionAllowed;

  bool get empty => entryCount <= 0;

  Map<String, Object?> toDeterministicMap() => {
    'hasPlayMessageId': true,
    'hasCorrelationId': correlationId != null && correlationId!.isNotEmpty,
    'packId': packId,
    'integrityReportKey': integrityReportKey,
    'projectedPackStatus': projectedPackStatus.name,
    'policyVersion': policyVersion,
    'budgetVersion': budgetVersion,
    'entryCount': entryCount,
    'totalScalars': totalScalars,
    'hasLimitations': hasLimitations,
    'hasTruncatedEntries': hasTruncatedEntries,
    'externalTransmissionAllowed': externalTransmissionAllowed,
    'entries': entries.map((e) => e.toDeterministicMap()).toList(),
  };

  /// FEATURE-021 order: kind ASC → support DESC (conservative first) → digest.
  static int _compareEntries(
    PlayConsentedRequestProjectedEntry a,
    PlayConsentedRequestProjectedEntry b,
  ) {
    final byKind = a.kind.sortRank.compareTo(b.kind.sortRank);
    if (byKind != 0) return byKind;
    final bySup = b.support.conservativeRank.compareTo(
      a.support.conservativeRank,
    );
    if (bySup != 0) return bySup;
    return a.contentDigest.compareTo(b.contentDigest);
  }

  static bool _prefHex(String value, String prefix) {
    if (!value.startsWith(prefix)) return false;
    return isPlayConsentedRequestHex16(value.substring(prefix.length));
  }
}
