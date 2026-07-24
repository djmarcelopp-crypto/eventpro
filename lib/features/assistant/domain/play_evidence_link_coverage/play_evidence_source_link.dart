import '../play_evidence_explorer/play_evidence_allowed_entity_kind.dart';
import '../play_evidence_explorer/play_evidence_entity_id.dart';
import '../play_evidence_explorer/play_evidence_link_intent.dart';
import 'play_evidence_link_coverage_stable_digest.dart';

/// FEATURE-019 — typed source link projected from a tool reference.
class PlayEvidenceSourceLink {
  factory PlayEvidenceSourceLink({
    required PlayEvidenceAllowedEntityKind kind,
    required String entityId,
    required PlayEvidenceLinkIntent intent,
    required List<String> structuredKeys,
  }) {
    if (!isValidPlayEvidenceEntityId(entityId)) {
      throw ArgumentError.value(entityId, 'entityId', 'invalid entity id');
    }
    if (intent.kind != kind || intent.entityId != entityId) {
      throw ArgumentError(
        'intent.kind/entityId must match source link kind/entityId',
      );
    }
    final unique = <String>{
      for (final raw in structuredKeys)
        if (raw.trim().isNotEmpty) raw.trim(),
    }.toList()..sort();
    final id =
        'pels|${playEvidenceLinkCoverageStableDigest('${kind.name}|$entityId')}';
    return PlayEvidenceSourceLink._(
      id: id,
      kind: kind,
      entityId: entityId,
      intent: intent,
      structuredKeys: List.unmodifiable(unique),
    );
  }

  const PlayEvidenceSourceLink._({
    required this.id,
    required this.kind,
    required this.entityId,
    required this.intent,
    required this.structuredKeys,
  });

  final String id;
  final PlayEvidenceAllowedEntityKind kind;
  final String entityId;
  final PlayEvidenceLinkIntent intent;
  final List<String> structuredKeys;

  String get kindLabelPt => switch (kind) {
    PlayEvidenceAllowedEntityKind.client => 'Cliente',
    PlayEvidenceAllowedEntityKind.quote => 'Orçamento',
    PlayEvidenceAllowedEntityKind.agendaBlock => 'Agenda',
    PlayEvidenceAllowedEntityKind.equipment => 'Equipamento',
    PlayEvidenceAllowedEntityKind.contract => 'Contrato',
    PlayEvidenceAllowedEntityKind.invoice => 'Fatura',
  };

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'kind': kind.name,
    'entityIdLength': entityId.length,
    'intent': intent.toDeterministicMap(),
    'structuredKeyCount': structuredKeys.length,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayEvidenceSourceLink &&
          other.id == id &&
          other.kind == kind &&
          other.entityId == entityId &&
          other.intent == intent &&
          _eqKeys(other.structuredKeys, structuredKeys);

  @override
  int get hashCode =>
      Object.hash(id, kind, entityId, intent, Object.hashAll(structuredKeys));
}

bool _eqKeys(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
