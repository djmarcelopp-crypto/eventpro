import 'play_ai_consent_stable_digest.dart';
import 'play_ai_consent_types.dart';

/// FEATURE-022 — structural-only pack projection (no business content).
class PlayAiConsentPackProjection {
  factory PlayAiConsentPackProjection({
    required String playMessageId,
    required String packId,
    required String integrityReportKey,
    required PlayAiConsentProjectedPackStatus projectedPackStatus,
    required int policyVersion,
    required int budgetVersion,
    required int entryCount,
    required int sourceCount,
    required int totalScalars,
    required int truncatedEntries,
    required int truncatedByBudget,
    required int materialSanitizations,
    required int duplicatesCollapsed,
    required int continuityRejected,
    required int sourcesExcludedByBudget,
    required Map<PlayAiConsentProjectedEntryKind, int> entryKindHistogram,
    required Map<PlayAiConsentProjectedSupport, int> supportHistogram,
    required bool hasSources,
    required bool hasTruncatedEntries,
    required bool hasLimitations,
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
    if (!_isPrefixedHex16(packId, 'pgcp|')) {
      throw ArgumentError.value(packId, 'packId', 'pgcp|<hex16>');
    }
    if (!isPlayAiConsentHex16(integrityReportKey)) {
      throw ArgumentError.value(
        integrityReportKey,
        'integrityReportKey',
        'hex16 only',
      );
    }
    if (policyVersion < 1 || budgetVersion < 1) {
      throw ArgumentError('policyVersion/budgetVersion must be >= 1');
    }
    for (final c in [
      entryCount,
      sourceCount,
      totalScalars,
      truncatedEntries,
      truncatedByBudget,
      materialSanitizations,
      duplicatesCollapsed,
      continuityRejected,
      sourcesExcludedByBudget,
    ]) {
      if (c < 0) throw ArgumentError('counters must be non-negative');
    }
    _validateHistogram(entryKindHistogram, 'entryKindHistogram');
    _validateHistogram(supportHistogram, 'supportHistogram');
    final kindSum = entryKindHistogram.values.fold<int>(0, (a, b) => a + b);
    if (kindSum != entryCount) {
      throw ArgumentError('entryKindHistogram must sum to entryCount');
    }
    final supportSum = supportHistogram.values.fold<int>(0, (a, b) => a + b);
    if (supportSum != entryCount) {
      throw ArgumentError('supportHistogram must sum to entryCount');
    }
    if (hasSources != (sourceCount > 0)) {
      throw ArgumentError('hasSources must equal sourceCount > 0');
    }
    if (truncatedEntries > 0 && !hasTruncatedEntries) {
      throw ArgumentError('truncatedEntries > 0 requires hasTruncatedEntries');
    }
    final limitationCount =
        entryKindHistogram[PlayAiConsentProjectedEntryKind.limitation] ?? 0;
    if (hasLimitations != (limitationCount > 0)) {
      throw ArgumentError(
        'hasLimitations must match limitation entries in histogram',
      );
    }

    return PlayAiConsentPackProjection._(
      playMessageId: msg,
      correlationId: correlationId,
      packId: packId,
      integrityReportKey: integrityReportKey,
      projectedPackStatus: projectedPackStatus,
      policyVersion: policyVersion,
      budgetVersion: budgetVersion,
      entryCount: entryCount,
      sourceCount: sourceCount,
      totalScalars: totalScalars,
      truncatedEntries: truncatedEntries,
      truncatedByBudget: truncatedByBudget,
      materialSanitizations: materialSanitizations,
      duplicatesCollapsed: duplicatesCollapsed,
      continuityRejected: continuityRejected,
      sourcesExcludedByBudget: sourcesExcludedByBudget,
      entryKindHistogram: Map.unmodifiable(
        Map<PlayAiConsentProjectedEntryKind, int>.from(entryKindHistogram),
      ),
      supportHistogram: Map.unmodifiable(
        Map<PlayAiConsentProjectedSupport, int>.from(supportHistogram),
      ),
      hasSources: hasSources,
      hasTruncatedEntries: hasTruncatedEntries,
      hasLimitations: hasLimitations,
    );
  }

  const PlayAiConsentPackProjection._({
    required this.playMessageId,
    required this.packId,
    required this.integrityReportKey,
    required this.projectedPackStatus,
    required this.policyVersion,
    required this.budgetVersion,
    required this.entryCount,
    required this.sourceCount,
    required this.totalScalars,
    required this.truncatedEntries,
    required this.truncatedByBudget,
    required this.materialSanitizations,
    required this.duplicatesCollapsed,
    required this.continuityRejected,
    required this.sourcesExcludedByBudget,
    required this.entryKindHistogram,
    required this.supportHistogram,
    required this.hasSources,
    required this.hasTruncatedEntries,
    required this.hasLimitations,
    this.correlationId,
  });

  final String playMessageId;
  final String? correlationId;
  final String packId;
  final String integrityReportKey;
  final PlayAiConsentProjectedPackStatus projectedPackStatus;
  final int policyVersion;
  final int budgetVersion;
  final int entryCount;
  final int sourceCount;
  final int totalScalars;
  final int truncatedEntries;
  final int truncatedByBudget;
  final int materialSanitizations;
  final int duplicatesCollapsed;
  final int continuityRejected;
  final int sourcesExcludedByBudget;
  final Map<PlayAiConsentProjectedEntryKind, int> entryKindHistogram;
  final Map<PlayAiConsentProjectedSupport, int> supportHistogram;
  final bool hasSources;
  final bool hasTruncatedEntries;
  final bool hasLimitations;

  bool get empty => entryCount <= 0;

  String get entryKindHistogramCanon {
    final keys = entryKindHistogram.keys.toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return keys.map((k) => '${k.name}:${entryKindHistogram[k]}').join(',');
  }

  String get supportHistogramCanon {
    final keys = supportHistogram.keys.toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return keys.map((k) => '${k.name}:${supportHistogram[k]}').join(',');
  }

  String get structuralCountersCanon =>
      '$entryCount|$sourceCount|$totalScalars|'
      '$truncatedEntries|$truncatedByBudget|$materialSanitizations|'
      '$duplicatesCollapsed|$continuityRejected|$sourcesExcludedByBudget';

  String get limitationFlagsCanon =>
      '${hasLimitations ? 1 : 0}|'
      '${hasTruncatedEntries ? 1 : 0}|'
      '${hasSources ? 1 : 0}';

  Map<String, Object?> toDeterministicMap() => {
    'hasPlayMessageId': true,
    'hasCorrelationId': correlationId != null && correlationId!.isNotEmpty,
    'packId': packId,
    'integrityReportKey': integrityReportKey,
    'projectedPackStatus': projectedPackStatus.name,
    'policyVersion': policyVersion,
    'budgetVersion': budgetVersion,
    'entryCount': entryCount,
    'sourceCount': sourceCount,
    'totalScalars': totalScalars,
    'truncatedEntries': truncatedEntries,
    'truncatedByBudget': truncatedByBudget,
    'materialSanitizations': materialSanitizations,
    'duplicatesCollapsed': duplicatesCollapsed,
    'continuityRejected': continuityRejected,
    'sourcesExcludedByBudget': sourcesExcludedByBudget,
    'entryKindHistogram': _sortedNameCounts(entryKindHistogram),
    'supportHistogram': _sortedNameCounts(supportHistogram),
    'hasSources': hasSources,
    'hasTruncatedEntries': hasTruncatedEntries,
    'hasLimitations': hasLimitations,
  };

  static Map<String, int> _sortedNameCounts<T extends Enum>(Map<T, int> hist) {
    final entries = hist.entries.toList()
      ..sort((a, b) => a.key.name.compareTo(b.key.name));
    return Map<String, int>.fromEntries(
      entries.map((e) => MapEntry(e.key.name, e.value)),
    );
  }

  static bool _isPrefixedHex16(String value, String prefix) {
    if (!value.startsWith(prefix)) return false;
    return isPlayAiConsentHex16(value.substring(prefix.length));
  }

  static void _validateHistogram<T extends Enum>(
    Map<T, int> hist,
    String field,
  ) {
    for (final e in hist.entries) {
      if (e.value < 0) {
        throw ArgumentError.value(e.value, field, 'negative count');
      }
    }
  }
}
