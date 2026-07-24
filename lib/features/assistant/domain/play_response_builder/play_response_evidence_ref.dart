/// FEATURE-014 — reference to an evidence claim from an upstream source.
class PlayResponseEvidenceRef {
  const PlayResponseEvidenceRef({
    required this.id,
    required this.sourceType,
    required this.sourceId,
    required this.claim,
  });

  final String id;
  final String sourceType;
  final String sourceId;
  final String claim;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'sourceType': sourceType,
    'sourceId': sourceId,
    'claimLength': claim.length,
    'createsFact': false,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayResponseEvidenceRef &&
          other.id == id &&
          other.sourceType == sourceType &&
          other.sourceId == sourceId &&
          other.claim == claim;

  @override
  int get hashCode => Object.hash(id, sourceType, sourceId, claim);
}
