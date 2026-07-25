import 'play_turn_artifact_kind.dart';
import 'play_turn_integrity_issue_code.dart';
import 'play_turn_integrity_severity.dart';
import 'play_turn_integrity_stable_digest.dart';

/// FEATURE-020 — one cataloged integrity issue (immutable).
class PlayTurnIntegrityIssue {
  /// [relatedArtifactKey] must be null or an official opaque hex16 digest.
  factory PlayTurnIntegrityIssue({
    required PlayTurnIntegrityIssueCode code,
    required PlayTurnArtifactKind artifactKind,
    String? relatedArtifactKey,
  }) {
    final key = relatedArtifactKey;
    if (key != null && !isPlayTurnIntegrityOpaqueRelatedKey(key)) {
      throw ArgumentError.value(
        relatedArtifactKey,
        'relatedArtifactKey',
        'must be null or opaque hex16 digest matching ^[0-9a-f]{16}\$',
      );
    }
    return PlayTurnIntegrityIssue._build(
      code: code,
      artifactKind: artifactKind,
      relatedArtifactKey: key,
    );
  }

  /// Digests [relatedMaterial] into an opaque relatedArtifactKey (preferred).
  factory PlayTurnIntegrityIssue.related({
    required PlayTurnIntegrityIssueCode code,
    required PlayTurnArtifactKind artifactKind,
    required String relatedMaterial,
  }) {
    if (relatedMaterial.isEmpty) {
      throw ArgumentError.value(
        relatedMaterial,
        'relatedMaterial',
        'must be non-empty',
      );
    }
    return PlayTurnIntegrityIssue._build(
      code: code,
      artifactKind: artifactKind,
      relatedArtifactKey: playTurnIntegrityRelatedKey(relatedMaterial),
    );
  }

  factory PlayTurnIntegrityIssue._build({
    required PlayTurnIntegrityIssueCode code,
    required PlayTurnArtifactKind artifactKind,
    required String? relatedArtifactKey,
  }) {
    final severity = code.severity;
    final material =
        '${artifactKind.name}|${code.name}|${relatedArtifactKey ?? ''}';
    return PlayTurnIntegrityIssue._(
      id: 'pti|${playTurnIntegrityStableDigest(material)}',
      code: code,
      severity: severity,
      artifactKind: artifactKind,
      relatedArtifactKey: relatedArtifactKey,
      labelPt: code.labelPt,
    );
  }

  const PlayTurnIntegrityIssue._({
    required this.id,
    required this.code,
    required this.severity,
    required this.artifactKind,
    required this.relatedArtifactKey,
    required this.labelPt,
  });

  final String id;
  final PlayTurnIntegrityIssueCode code;
  final PlayTurnIntegritySeverity severity;
  final PlayTurnArtifactKind artifactKind;

  /// Opaque digest only — never a raw upstream id.
  final String? relatedArtifactKey;
  final String labelPt;

  String get dedupeKey =>
      '${artifactKind.name}|${code.name}|${relatedArtifactKey ?? ''}';

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'code': code.name,
    'severity': severity.name,
    'artifactKind': artifactKind.name,
    'hasRelatedArtifactKey': relatedArtifactKey != null,
    'relatedArtifactKeyLength': relatedArtifactKey?.length,
    'labelLength': labelPt.length,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayTurnIntegrityIssue &&
          other.id == id &&
          other.code == code &&
          other.severity == severity &&
          other.artifactKind == artifactKind &&
          other.relatedArtifactKey == relatedArtifactKey;

  @override
  int get hashCode =>
      Object.hash(id, code, severity, artifactKind, relatedArtifactKey);
}
