import '../play_evidence_explorer/play_evidence_allowed_entity_kind.dart';
import '../play_evidence_explorer/play_evidence_entity_id.dart';
import '../play_evidence_explorer/play_evidence_item.dart';
import '../play_evidence_explorer/play_evidence_link_intent.dart';
import 'play_evidence_link_association.dart';
import 'play_evidence_link_coverage_bundle.dart';
import 'play_evidence_link_coverage_input.dart';
import 'play_evidence_source_link.dart';

/// FEATURE-019 — deterministic projection of tool references → source links.
///
/// Pure Dart — no Flutter / router / presentation imports.
class LocalPlayEvidenceLinkCoverageEngine {
  const LocalPlayEvidenceLinkCoverageEngine();

  /// Alias table: received kind → navigable 015 kind. Unknown → null (reject).
  static PlayEvidenceAllowedEntityKind? normalizeAlias(String? rawKind) {
    if (rawKind == null) return null;
    final k = rawKind.trim();
    if (k.isEmpty) return null;
    return switch (k) {
      'client' || 'customer' => PlayEvidenceAllowedEntityKind.client,
      'quote' => PlayEvidenceAllowedEntityKind.quote,
      'agendaBlock' || 'schedule' => PlayEvidenceAllowedEntityKind.agendaBlock,
      'equipment' => PlayEvidenceAllowedEntityKind.equipment,
      'contract' => PlayEvidenceAllowedEntityKind.contract,
      'invoice' => PlayEvidenceAllowedEntityKind.invoice,
      _ => null,
    };
  }

  PlayEvidenceLinkCoverageComposeOutput compose(
    PlayEvidenceLinkCoverageInput input,
  ) {
    var accepted = 0;
    var rejected = 0;
    final byKey = <String, _Acc>{};

    for (final ref in input.references) {
      final kind = normalizeAlias(ref.kind);
      final value = ref.value?.trim();
      if (kind == null ||
          value == null ||
          value.isEmpty ||
          !isValidPlayEvidenceEntityId(value)) {
        rejected++;
        continue;
      }
      // key never defines kind — only merged after accept.
      accepted++;
      final dedupeKey = '${kind.name}|$value';
      final existing = byKey[dedupeKey];
      if (existing != null) {
        existing.occurrenceCount++;
        if (ref.key.trim().isNotEmpty) existing.keys.add(ref.key.trim());
        continue;
      }
      byKey[dedupeKey] = _Acc(
        kind: kind,
        entityId: value,
        keys: {if (ref.key.trim().isNotEmpty) ref.key.trim()},
      );
    }

    final allowsExact = input.allowsExactEvidenceMatch;
    final items = allowsExact
        ? (input.evidenceResult!.bundle!.allItems)
        : const <PlayEvidenceItem>[];

    final associations = <PlayEvidenceLinkAssociation>[];
    var duplicatesCollapsed = 0;

    for (final acc in byKey.values) {
      duplicatesCollapsed += acc.occurrenceCount - 1;
      final intent = PlayEvidenceLinkIntent.tryCreate(
        kindName: acc.kind.name,
        entityId: acc.entityId,
      )!;
      final sourceLink = PlayEvidenceSourceLink(
        kind: acc.kind,
        entityId: acc.entityId,
        intent: intent,
        structuredKeys: acc.keys.toList(),
      );

      final matchedIds = <String>{};
      if (allowsExact) {
        for (final item in items) {
          if (_itemMatches(item, acc.kind, acc.entityId)) {
            matchedIds.add(item.id);
          }
        }
      }

      final kindAssoc = matchedIds.isNotEmpty
          ? PlayEvidenceLinkAssociationKind.exactEvidenceMatch
          : PlayEvidenceLinkAssociationKind.consultedSource;

      associations.add(
        PlayEvidenceLinkAssociation(
          sourceLink: sourceLink,
          associationKind: kindAssoc,
          evidenceItemIds: matchedIds.toList(),
        ),
      );
    }

    // Sorting is owned by PlayEvidenceLinkCoverage (canonical order).
    final coverage = PlayEvidenceLinkCoverage(
      messageId: input.messageId,
      correlationId: input.correlationId,
      associations: associations,
    );

    return PlayEvidenceLinkCoverageComposeOutput(
      coverage: coverage,
      toolReferencesSeen: input.references.length,
      toolReferencesAccepted: accepted,
      toolReferencesRejected: rejected,
      duplicateLinksCollapsed: duplicatesCollapsed,
    );
  }

  bool _itemMatches(
    PlayEvidenceItem item,
    PlayEvidenceAllowedEntityKind kind,
    String entityId,
  ) {
    if (item.source.sourceId != entityId) return false;
    final intentKind = item.link.intent?.kind;
    if (intentKind != null) return intentKind == kind;
    return item.source.sourceType == kind.name;
  }
}

/// Engine output before facade status mapping.
class PlayEvidenceLinkCoverageComposeOutput {
  const PlayEvidenceLinkCoverageComposeOutput({
    required this.coverage,
    required this.toolReferencesSeen,
    required this.toolReferencesAccepted,
    required this.toolReferencesRejected,
    required this.duplicateLinksCollapsed,
  });

  final PlayEvidenceLinkCoverage coverage;
  final int toolReferencesSeen;
  final int toolReferencesAccepted;
  final int toolReferencesRejected;
  final int duplicateLinksCollapsed;
}

class _Acc {
  _Acc({required this.kind, required this.entityId, required this.keys})
    : occurrenceCount = 1;

  final PlayEvidenceAllowedEntityKind kind;
  final String entityId;
  final Set<String> keys;
  int occurrenceCount;
}
