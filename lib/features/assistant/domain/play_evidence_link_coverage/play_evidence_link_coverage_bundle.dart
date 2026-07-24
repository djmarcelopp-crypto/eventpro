import '../play_evidence_explorer/play_evidence_allowed_entity_kind.dart';
import 'play_evidence_link_association.dart';
import 'play_evidence_link_coverage_stable_digest.dart';

/// FEATURE-019 — immutable coverage bundle for one PLAY message.
class PlayEvidenceLinkCoverage {
  factory PlayEvidenceLinkCoverage({
    required String messageId,
    required String? correlationId,
    required List<PlayEvidenceLinkAssociation> associations,
  }) {
    if (messageId.trim().isEmpty) {
      throw ArgumentError.value(messageId, 'messageId', 'must be non-empty');
    }
    final ordered = List<PlayEvidenceLinkAssociation>.of(associations)
      ..sort(compareAssociations);
    final material = _pelcMaterial(
      messageId: messageId,
      correlationId: correlationId,
      associations: ordered,
    );
    final id = 'pelc|${playEvidenceLinkCoverageStableDigest(material)}';
    return PlayEvidenceLinkCoverage._(
      id: id,
      messageId: messageId,
      correlationId: correlationId,
      associations: List.unmodifiable(ordered),
    );
  }

  const PlayEvidenceLinkCoverage._({
    required this.id,
    required this.messageId,
    required this.correlationId,
    required this.associations,
  });

  /// Fixed allowlist sort order for associations.
  static const List<PlayEvidenceAllowedEntityKind> kindSortOrder = [
    PlayEvidenceAllowedEntityKind.client,
    PlayEvidenceAllowedEntityKind.quote,
    PlayEvidenceAllowedEntityKind.agendaBlock,
    PlayEvidenceAllowedEntityKind.equipment,
    PlayEvidenceAllowedEntityKind.contract,
    PlayEvidenceAllowedEntityKind.invoice,
  ];

  /// Canonical association ordering (exact first → kind → entityId → link id).
  static int compareAssociations(
    PlayEvidenceLinkAssociation a,
    PlayEvidenceLinkAssociation b,
  ) {
    final byExact = _exactRank(
      a.associationKind,
    ).compareTo(_exactRank(b.associationKind));
    if (byExact != 0) return byExact;
    final byKind = kindSortOrder
        .indexOf(a.sourceLink.kind)
        .compareTo(kindSortOrder.indexOf(b.sourceLink.kind));
    if (byKind != 0) return byKind;
    final byEntity = a.sourceLink.entityId.compareTo(b.sourceLink.entityId);
    if (byEntity != 0) return byEntity;
    return a.sourceLink.id.compareTo(b.sourceLink.id);
  }

  static int _exactRank(PlayEvidenceLinkAssociationKind k) =>
      k == PlayEvidenceLinkAssociationKind.exactEvidenceMatch ? 0 : 1;

  final String id;
  final String messageId;
  final String? correlationId;
  final List<PlayEvidenceLinkAssociation> associations;

  int get associationCount => associations.length;

  bool get empty => associations.isEmpty;

  int get exactCount => associations
      .where(
        (a) =>
            a.associationKind ==
            PlayEvidenceLinkAssociationKind.exactEvidenceMatch,
      )
      .length;

  int get consultedCount => associations
      .where(
        (a) =>
            a.associationKind ==
            PlayEvidenceLinkAssociationKind.consultedSource,
      )
      .length;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'messageId': messageId,
    'hasCorrelationId': correlationId != null,
    'associationCount': associationCount,
    'exactCount': exactCount,
    'consultedCount': consultedCount,
    'empty': empty,
    'associations': associations.map((a) => a.toDeterministicMap()).toList(),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayEvidenceLinkCoverage &&
          other.id == id &&
          other.messageId == messageId &&
          other.correlationId == correlationId &&
          _eqA(other.associations, associations);

  @override
  int get hashCode =>
      Object.hash(id, messageId, correlationId, Object.hashAll(associations));
}

String _pelcMaterial({
  required String messageId,
  required String? correlationId,
  required List<PlayEvidenceLinkAssociation> associations,
}) {
  final buf = StringBuffer()
    ..write(messageId)
    ..write('|')
    ..write(correlationId ?? '');
  for (final a in associations) {
    buf
      ..write('|')
      ..write(a.sourceLink.id)
      ..write('|')
      ..write(a.associationKind.name)
      ..write('|')
      ..write(a.evidenceItemIds.join(','));
  }
  return buf.toString();
}

bool _eqA(
  List<PlayEvidenceLinkAssociation> a,
  List<PlayEvidenceLinkAssociation> b,
) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
