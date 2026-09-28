import 'play_synthesis_item.dart';

/// C4 — titled group of synthesized items (semantic section of a reply).
class PlaySynthesisSection {
  const PlaySynthesisSection({
    required this.id,
    required this.title,
    required this.items,
  });

  final String id;
  final String title;
  final List<PlaySynthesisItem> items;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'titleLength': title.length,
    'itemCount': items.length,
    'itemIds': items.map((i) => i.id).toList(),
  };
}
