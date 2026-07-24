import '../play_response_builder/play_response_section_kind.dart';

/// FEATURE-015 — typed section provenance from the FEATURE-014 blueprint.
class PlayEvidenceSectionRef {
  const PlayEvidenceSectionRef({
    required this.id,
    required this.kind,
    required this.displayOrder,
  });

  final String id;
  final PlayResponseSectionKind kind;
  final int displayOrder;

  String get title => kind.labelPt;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'kind': kind.name,
    'displayOrder': displayOrder,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayEvidenceSectionRef &&
          other.id == id &&
          other.kind == kind &&
          other.displayOrder == displayOrder;

  @override
  int get hashCode => Object.hash(id, kind, displayOrder);
}
