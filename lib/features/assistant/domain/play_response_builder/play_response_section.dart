import 'play_response_item.dart';
import 'play_response_section_kind.dart';

/// FEATURE-014 — ordered section inside a blueprint.
class PlayResponseSection {
  factory PlayResponseSection({
    required String id,
    required PlayResponseSectionKind kind,
    required List<PlayResponseItem> items,
  }) {
    return PlayResponseSection._(
      id: id,
      kind: kind,
      items: List.unmodifiable(List<PlayResponseItem>.of(items)),
    );
  }

  const PlayResponseSection._({
    required this.id,
    required this.kind,
    required this.items,
  });

  final String id;
  final PlayResponseSectionKind kind;
  final List<PlayResponseItem> items;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'kind': kind.name,
    'itemCount': items.length,
    'itemIds': items.map((i) => i.id).toList(),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayResponseSection &&
          other.id == id &&
          other.kind == kind &&
          _itemsEq(other.items, items);

  @override
  int get hashCode => Object.hash(id, kind, Object.hashAll(items));
}

bool _itemsEq(List<PlayResponseItem> a, List<PlayResponseItem> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
