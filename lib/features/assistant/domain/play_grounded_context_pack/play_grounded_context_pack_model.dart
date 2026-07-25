import 'play_grounded_context_budget.dart';
import 'play_grounded_context_entry.dart';
import 'play_grounded_context_policy.dart';
import 'play_grounded_context_source.dart';
import 'play_grounded_context_stable_digest.dart';
import 'play_grounded_context_types.dart';

/// FEATURE-021 — immutable grounded context pack.
class PlayGroundedContextPack {
  factory PlayGroundedContextPack({
    required String playMessageId,
    required String correlationId,
    required String integrityReportId,
    required List<PlayGroundedContextEntry> entries,
    required List<PlayGroundedContextSource> sources,
    required int truncatedEntries,
    required int truncatedByBudget,
    required int materialSanitizations,
    required int duplicatesCollapsed,
    required int continuityRejected,
    required int sourcesExcludedByBudget,
  }) {
    if (playMessageId.trim().isEmpty || correlationId.trim().isEmpty) {
      throw ArgumentError('playMessageId/correlationId non-empty');
    }
    if (!_isPtirId(integrityReportId)) {
      throw ArgumentError.value(
        integrityReportId,
        'integrityReportId',
        'must match ptir|<hex16>',
      );
    }
    // Convert upstream report id to opaque key immediately — never store raw.
    final integrityReportKey = playGroundedContextStableDigest(
      'integrityReport|$integrityReportId',
    );

    for (final c in [
      truncatedEntries,
      truncatedByBudget,
      materialSanitizations,
      duplicatesCollapsed,
      continuityRejected,
      sourcesExcludedByBudget,
    ]) {
      if (c < 0) {
        throw ArgumentError('counters must be non-negative');
      }
    }

    // Semantic dedupe by kind|normalizedContentDigest (does NOT bump
    // duplicatesCollapsed — that remains the upstream counter).
    final bySemantic = <String, PlayGroundedContextEntry>{};
    for (final e in entries) {
      final key = e.dedupeKey;
      final existing = bySemantic[key];
      if (existing == null) {
        bySemantic[key] = e;
        continue;
      }
      final mergedSupport = PlayGroundedContextSupport.moreConservative(
        existing.support,
        e.support,
      );
      final src = {...existing.opaqueSourceKeys, ...e.opaqueSourceKeys}.toList()
        ..sort();
      final evk = {
        ...existing.opaqueEvidenceKeys,
        ...e.opaqueEvidenceKeys,
      }.toList()..sort();
      bySemantic[key] = PlayGroundedContextEntry(
        kind: existing.kind,
        support: mergedSupport,
        text: existing.text,
        truncated: existing.truncated || e.truncated,
        opaqueSourceKeys: src,
        opaqueEvidenceKeys: evk,
      );
    }

    final orderedEntries = bySemantic.values.toList()
      ..sort((a, b) {
        final byKind = a.kind.sortRank.compareTo(b.kind.sortRank);
        if (byKind != 0) return byKind;
        final bySup = b.support.conservativeRank.compareTo(
          a.support.conservativeRank,
        );
        if (bySup != 0) return bySup;
        return a.id.compareTo(b.id);
      });
    if (orderedEntries.length > PlayGroundedContextBudget.maxEntries) {
      throw ArgumentError('entries exceed maxEntries');
    }

    // Referenced source keys from canonical entries.
    final referencedKeys = <String>{
      for (final e in orderedEntries) ...e.opaqueSourceKeys,
    };

    // Canonicalize sources: dedupe by id, drop unreferenced non-consulted.
    final sourceById = <String, PlayGroundedContextSource>{};
    for (final s in sources) {
      sourceById.putIfAbsent(s.id, () => s);
    }
    final filteredSources = <PlayGroundedContextSource>[];
    for (final s in sourceById.values) {
      final referenced = referencedKeys.contains(s.ref.opaqueKey);
      if (s.consulted) {
        filteredSources.add(s);
        continue;
      }
      if (!referenced) {
        throw ArgumentError(
          'non-consulted source ${s.id} is not referenced by any entry',
        );
      }
      filteredSources.add(s);
    }
    filteredSources.sort((a, b) => a.id.compareTo(b.id));
    if (filteredSources.length > PlayGroundedContextBudget.maxSources) {
      throw ArgumentError('sources exceed maxSources');
    }

    final sourceKeyIndex = <String, PlayGroundedContextSource>{};
    for (final s in filteredSources) {
      final prev = sourceKeyIndex[s.ref.opaqueKey];
      if (prev != null && prev.id != s.id) {
        throw ArgumentError('duplicate opaqueSourceKey across sources');
      }
      sourceKeyIndex[s.ref.opaqueKey] = s;
    }

    final kindCounts = <PlayGroundedContextEntryKind, int>{};
    var evidencePool = 0;
    var totalScalars = 0;
    for (final e in orderedEntries) {
      for (final key in e.opaqueSourceKeys) {
        final src = sourceKeyIndex[key];
        if (src == null) {
          throw ArgumentError(
            'orphan opaqueSourceKey $key — no matching pack source',
          );
        }
      }
      totalScalars += e.scalarCount;
      if (PlayGroundedContextBudget.sharesEvidencePool(e.kind)) {
        evidencePool++;
      } else {
        kindCounts[e.kind] = (kindCounts[e.kind] ?? 0) + 1;
      }
    }
    if (totalScalars > PlayGroundedContextBudget.maxTotalScalars) {
      throw ArgumentError('totalScalars exceed maxTotalScalars');
    }
    if (evidencePool > PlayGroundedContextBudget.maxEvidenceAndCorrelation) {
      throw ArgumentError('evidence+correlation pool exceeded');
    }
    for (final kind in PlayGroundedContextEntryKind.values) {
      if (PlayGroundedContextBudget.sharesEvidencePool(kind)) continue;
      final used = kindCounts[kind] ?? 0;
      if (used > PlayGroundedContextBudget.quotaFor(kind)) {
        throw ArgumentError('quota exceeded for ${kind.name}');
      }
    }

    final entryIds = orderedEntries.map((e) => e.id).join(',');
    final sourceIds = filteredSources.map((s) => s.id).join(',');
    final material =
        '$playMessageId|$correlationId|$integrityReportKey|'
        '${PlayGroundedContextPolicy.policyVersion}|'
        '${PlayGroundedContextBudget.budgetVersion}|'
        '$entryIds|$sourceIds|$truncatedEntries|$truncatedByBudget|'
        '$materialSanitizations|$duplicatesCollapsed|$continuityRejected|'
        '$sourcesExcludedByBudget';
    return PlayGroundedContextPack._(
      id: 'pgcp|${playGroundedContextStableDigest(material)}',
      playMessageId: playMessageId,
      correlationId: correlationId,
      integrityReportKey: integrityReportKey,
      entries: List.unmodifiable(orderedEntries),
      sources: List.unmodifiable(filteredSources),
      truncatedEntries: truncatedEntries,
      truncatedByBudget: truncatedByBudget,
      materialSanitizations: materialSanitizations,
      duplicatesCollapsed: duplicatesCollapsed,
      continuityRejected: continuityRejected,
      sourcesExcludedByBudget: sourcesExcludedByBudget,
      totalScalars: totalScalars,
    );
  }

  const PlayGroundedContextPack._({
    required this.id,
    required this.playMessageId,
    required this.correlationId,
    required this.integrityReportKey,
    required this.entries,
    required this.sources,
    required this.truncatedEntries,
    required this.truncatedByBudget,
    required this.materialSanitizations,
    required this.duplicatesCollapsed,
    required this.continuityRejected,
    required this.sourcesExcludedByBudget,
    required this.totalScalars,
  });

  final String id;
  final String playMessageId;
  final String correlationId;

  /// Opaque hex16 derived from `integrityReport|$ptirId` — never stores ptir.
  final String integrityReportKey;
  final List<PlayGroundedContextEntry> entries;
  final List<PlayGroundedContextSource> sources;
  final int truncatedEntries;
  final int truncatedByBudget;
  final int materialSanitizations;
  final int duplicatesCollapsed;
  final int continuityRejected;
  final int sourcesExcludedByBudget;
  final int totalScalars;

  PlayGroundedContextPolicy get policy => PlayGroundedContextPolicy.instance;

  int get entryCount => entries.length;
  int get sourceCount => sources.length;
  bool get empty => entries.isEmpty;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'playMessageId': playMessageId,
    'hasCorrelationId': true,
    'integrityReportKey': integrityReportKey,
    'policyVersion': PlayGroundedContextPolicy.policyVersion,
    'budgetVersion': PlayGroundedContextBudget.budgetVersion,
    'entryCount': entryCount,
    'sourceCount': sourceCount,
    'totalScalars': totalScalars,
    'truncatedEntries': truncatedEntries,
    'truncatedByBudget': truncatedByBudget,
    'materialSanitizations': materialSanitizations,
    'duplicatesCollapsed': duplicatesCollapsed,
    'continuityRejected': continuityRejected,
    'sourcesExcludedByBudget': sourcesExcludedByBudget,
    'externalTransmissionAllowed':
        PlayGroundedContextPolicy.externalTransmissionAllowed,
    'entries': entries.map((e) => e.toDeterministicMap()).toList(),
    'sources': sources.map((s) => s.toDeterministicMap()).toList(),
  };

  static bool _isPtirId(String id) {
    if (!id.startsWith('ptir|')) return false;
    return isPlayGroundedHex16(id.substring(5));
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayGroundedContextPack && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
