import 'play_evidence_source_link.dart';

/// FEATURE-019 — how a source link relates to FEATURE-015 evidence items.
enum PlayEvidenceLinkAssociationKind {
  exactEvidenceMatch,
  consultedSource;

  String get badgeLabelPt => switch (this) {
    PlayEvidenceLinkAssociationKind.exactEvidenceMatch => 'Ligada à evidência',
    PlayEvidenceLinkAssociationKind.consultedSource => 'Fonte consultada',
  };
}

/// FEATURE-019 — immutable association between a source link and evidence items.
class PlayEvidenceLinkAssociation {
  factory PlayEvidenceLinkAssociation({
    required PlayEvidenceSourceLink sourceLink,
    required PlayEvidenceLinkAssociationKind associationKind,
    required List<String> evidenceItemIds,
  }) {
    final ids = <String>{};
    for (final raw in evidenceItemIds) {
      final id = raw.trim();
      if (id.isEmpty) {
        throw ArgumentError(
          'evidenceItemIds must not contain empty or blank strings',
        );
      }
      ids.add(id);
    }
    final ordered = ids.toList()..sort();
    if (associationKind == PlayEvidenceLinkAssociationKind.consultedSource &&
        ordered.isNotEmpty) {
      throw ArgumentError(
        'consultedSource associations must have empty evidenceItemIds',
      );
    }
    if (associationKind == PlayEvidenceLinkAssociationKind.exactEvidenceMatch &&
        ordered.isEmpty) {
      throw ArgumentError(
        'exactEvidenceMatch associations require one or more evidenceItemIds',
      );
    }
    return PlayEvidenceLinkAssociation._(
      sourceLink: sourceLink,
      associationKind: associationKind,
      evidenceItemIds: List.unmodifiable(ordered),
    );
  }

  const PlayEvidenceLinkAssociation._({
    required this.sourceLink,
    required this.associationKind,
    required this.evidenceItemIds,
  });

  final PlayEvidenceSourceLink sourceLink;
  final PlayEvidenceLinkAssociationKind associationKind;

  /// Ordered, unique, immutable. Empty for consultedSource; ≥1 for exact.
  final List<String> evidenceItemIds;

  Map<String, Object?> toDeterministicMap() => {
    'sourceLink': sourceLink.toDeterministicMap(),
    'associationKind': associationKind.name,
    'evidenceItemIdCount': evidenceItemIds.length,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayEvidenceLinkAssociation &&
          other.sourceLink == sourceLink &&
          other.associationKind == associationKind &&
          _eqIds(other.evidenceItemIds, evidenceItemIds);

  @override
  int get hashCode =>
      Object.hash(sourceLink, associationKind, Object.hashAll(evidenceItemIds));
}

bool _eqIds(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
