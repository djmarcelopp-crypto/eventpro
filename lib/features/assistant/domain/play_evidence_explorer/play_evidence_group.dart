import '../play_response_builder/play_response_section_kind.dart';
import 'play_evidence_item.dart';
import 'play_evidence_section_ref.dart';

/// FEATURE-015 — group of evidence items under one real response section.
class PlayEvidenceGroup {
  factory PlayEvidenceGroup({
    required String id,
    required PlayEvidenceSectionRef section,
    required List<PlayEvidenceItem> items,
  }) {
    return PlayEvidenceGroup._(
      id: id,
      section: section,
      items: List.unmodifiable(List<PlayEvidenceItem>.of(items)),
    );
  }

  const PlayEvidenceGroup._({
    required this.id,
    required this.section,
    required this.items,
  });

  final String id;
  final PlayEvidenceSectionRef section;
  final List<PlayEvidenceItem> items;

  String get sectionId => section.id;
  PlayResponseSectionKind get sectionKind => section.kind;
  int get displayOrder => section.displayOrder;
  String get title => section.title;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'section': section.toDeterministicMap(),
    'titleLength': title.length,
    'itemCount': items.length,
    'itemIds': items.map((i) => i.id).toList(),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayEvidenceGroup &&
          other.id == id &&
          other.section == section &&
          _eq(other.items, items);

  @override
  int get hashCode => Object.hash(id, section, Object.hashAll(items));
}

bool _eq(List<PlayEvidenceItem> a, List<PlayEvidenceItem> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
