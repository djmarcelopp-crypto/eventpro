import 'play_evidence_allowed_entity_kind.dart';
import 'play_evidence_entity_id.dart';

/// FEATURE-015 — typed navigation intent (no concrete path / Flutter).
class PlayEvidenceLinkIntent {
  const PlayEvidenceLinkIntent({required this.kind, required this.entityId});

  final PlayEvidenceAllowedEntityKind kind;
  final String entityId;

  /// Returns null when [kindName] is unknown or [entityId] fails validation.
  static PlayEvidenceLinkIntent? tryCreate({
    required String kindName,
    required String entityId,
  }) {
    PlayEvidenceAllowedEntityKind? kind;
    for (final k in PlayEvidenceAllowedEntityKind.values) {
      if (k.name == kindName) {
        kind = k;
        break;
      }
    }
    if (kind == null) return null;
    if (!isValidPlayEvidenceEntityId(entityId)) return null;
    return PlayEvidenceLinkIntent(kind: kind, entityId: entityId);
  }

  Map<String, Object?> toDeterministicMap() => {
    'kind': kind.name,
    'entityIdLength': entityId.length,
    'hasPath': false,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayEvidenceLinkIntent &&
          other.kind == kind &&
          other.entityId == entityId;

  @override
  int get hashCode => Object.hash(kind, entityId);
}
