import 'play_decision_brief_item.dart';
import 'play_decision_brief_section_kind.dart';

/// FEATURE-016 — one Decision Brief section.
class PlayDecisionBriefSection {
  factory PlayDecisionBriefSection({
    required String id,
    required PlayDecisionBriefSectionKind kind,
    required List<PlayDecisionBriefItem> items,
  }) {
    return PlayDecisionBriefSection._(
      id: id,
      kind: kind,
      title: kind.labelPt,
      items: List.unmodifiable(List<PlayDecisionBriefItem>.of(items)),
      displayOrder: kind.displayOrder,
    );
  }

  const PlayDecisionBriefSection._({
    required this.id,
    required this.kind,
    required this.title,
    required this.items,
    required this.displayOrder,
  });

  final String id;
  final PlayDecisionBriefSectionKind kind;
  final String title;
  final List<PlayDecisionBriefItem> items;
  final int displayOrder;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'kind': kind.name,
    'title': title,
    'itemCount': items.length,
    'displayOrder': displayOrder,
    'items': items.map((i) => i.toDeterministicMap()).toList(),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayDecisionBriefSection &&
          other.id == id &&
          other.kind == kind &&
          other.title == title &&
          other.displayOrder == displayOrder &&
          _eq(other.items, items);

  @override
  int get hashCode =>
      Object.hash(id, kind, title, displayOrder, Object.hashAll(items));
}

bool _eq(List<PlayDecisionBriefItem> a, List<PlayDecisionBriefItem> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
