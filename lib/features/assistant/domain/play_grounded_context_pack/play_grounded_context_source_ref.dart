import 'play_grounded_context_stable_digest.dart';
import 'play_grounded_context_types.dart';

/// FEATURE-021 — opaque source reference (never entityId / route / intent).
class PlayGroundedContextSourceRef {
  factory PlayGroundedContextSourceRef({
    required PlayGroundedContextSourceKind sourceKind,
    required PlayGroundedContextAssociationKind associationKind,
    required String opaqueSourceIdentity,
    required List<String> opaqueEvidenceKeys,
    required bool consulted,
  }) {
    if (!isPlayGroundedHex16(opaqueSourceIdentity)) {
      throw ArgumentError.value(
        opaqueSourceIdentity,
        'opaqueSourceIdentity',
        'hex16 only',
      );
    }
    final unique = playGroundedCanonicalHexKeys(
      opaqueEvidenceKeys,
      fieldName: 'opaqueEvidenceKeys',
    );
    switch (associationKind) {
      case PlayGroundedContextAssociationKind.exactEvidenceMatch:
        if (consulted) {
          throw ArgumentError('exactEvidenceMatch requires consulted=false');
        }
        if (unique.isEmpty) {
          throw ArgumentError(
            'exactEvidenceMatch requires non-empty opaqueEvidenceKeys',
          );
        }
      case PlayGroundedContextAssociationKind.consultedSource:
        if (!consulted) {
          throw ArgumentError('consultedSource requires consulted=true');
        }
        if (unique.isNotEmpty) {
          throw ArgumentError(
            'consultedSource requires empty opaqueEvidenceKeys',
          );
        }
      case PlayGroundedContextAssociationKind.none:
        if (consulted) {
          throw ArgumentError(
            'native none association requires consulted=false',
          );
        }
    }
    final consultedFlag = consulted ? '1' : '0';
    final material =
        '${sourceKind.name}|${associationKind.name}|$opaqueSourceIdentity|'
        '${unique.join(',')}|$consultedFlag';
    return PlayGroundedContextSourceRef._(
      id: 'pgcs|${playGroundedContextStableDigest(material)}',
      sourceKind: sourceKind,
      associationKind: associationKind,
      opaqueSourceIdentity: opaqueSourceIdentity,
      opaqueEvidenceKeys: List.unmodifiable(unique),
      consulted: consulted,
    );
  }

  const PlayGroundedContextSourceRef._({
    required this.id,
    required this.sourceKind,
    required this.associationKind,
    required this.opaqueSourceIdentity,
    required this.opaqueEvidenceKeys,
    required this.consulted,
  });

  final String id;
  final PlayGroundedContextSourceKind sourceKind;
  final PlayGroundedContextAssociationKind associationKind;
  final String opaqueSourceIdentity;
  final List<String> opaqueEvidenceKeys;
  final bool consulted;

  /// Hex16 of the pgcs id (entries reference sources by this key).
  String get opaqueKey => id.substring(5);

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'sourceKind': sourceKind.name,
    'associationKind': associationKind.name,
    'opaqueSourceIdentity': opaqueSourceIdentity,
    'opaqueEvidenceKeyCount': opaqueEvidenceKeys.length,
    'consulted': consulted,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayGroundedContextSourceRef && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
